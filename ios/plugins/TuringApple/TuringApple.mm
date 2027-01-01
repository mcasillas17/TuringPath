#import <AuthenticationServices/AuthenticationServices.h>
#import <GameKit/GameKit.h>
#import <Security/Security.h>
#import <UIKit/UIKit.h>

#include "core/config/engine.h"
#include "core/object/class_db.h"

@interface TPAppleRequest : NSObject <ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding>
@property(nonatomic, strong) UIWindow *window;
@property(nonatomic, strong) ASAuthorizationController *controller;
@end

static TPAppleRequest *request;

static NSDictionary *keychain_item(const String &key) {
    return @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: NSBundle.mainBundle.bundleIdentifier,
        (__bridge id)kSecAttrAccount: [NSString stringWithUTF8String:key.utf8().get_data()],
    };
}

static UIWindow *foreground_window() {
    UIWindow *anchor = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive ||
            ![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow) anchor = window;
        }
    }
    return anchor;
}

class TuringApple : public Object {
    GDCLASS(TuringApple, Object);

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("sign_in", "hashed_nonce"), &TuringApple::sign_in);
        ClassDB::bind_method(D_METHOD("read_secret", "key"), &TuringApple::read_secret);
        ClassDB::bind_method(D_METHOD("write_secret", "key", "value"), &TuringApple::write_secret);
        ClassDB::bind_method(D_METHOD("delete_secret", "key"), &TuringApple::delete_secret);
        ClassDB::bind_method(D_METHOD("games_login"), &TuringApple::games_login);
        ClassDB::bind_method(D_METHOD("games_active"), &TuringApple::games_active);
        ClassDB::bind_method(D_METHOD("games_report", "progress"), &TuringApple::games_report);
        ClassDB::bind_method(D_METHOD("games_show"), &TuringApple::games_show);
        ADD_SIGNAL(MethodInfo("games_ready", PropertyInfo(Variant::BOOL, "ok"), PropertyInfo(Variant::DICTIONARY, "progress")));
        ADD_SIGNAL(MethodInfo("games_reported", PropertyInfo(Variant::BOOL, "ok")));
        ADD_SIGNAL(MethodInfo("apple_id_token_result", PropertyInfo(Variant::STRING, "token"),
            PropertyInfo(Variant::STRING, "code"), PropertyInfo(Variant::STRING, "error")));
    }

public:
    void games_login();
    bool games_active();
    void games_report(const Dictionary &progress);
    void games_show();
    void sign_in(const String &hashed_nonce) {
        UIWindow *anchor = foreground_window();
        if (!anchor || request || hashed_nonce.is_empty()) {
            emit_signal("apple_id_token_result", "", "", "Apple sign-in unavailable.");
            return;
        }
        ASAuthorizationAppleIDRequest *auth = [[[ASAuthorizationAppleIDProvider alloc] init] createRequest];
        auth.nonce = [NSString stringWithUTF8String:hashed_nonce.utf8().get_data()];
        auth.requestedScopes = @[ASAuthorizationScopeEmail];
        request = [[TPAppleRequest alloc] init];
        request.window = anchor;
        request.controller = [[ASAuthorizationController alloc] initWithAuthorizationRequests:@[auth]];
        request.controller.delegate = request;
        request.controller.presentationContextProvider = request;
        [request.controller performRequests];
    }

    String read_secret(const String &key) {
        NSMutableDictionary *query = [keychain_item(key) mutableCopy];
        query[(__bridge id)kSecReturnData] = @YES;
        CFTypeRef result = nullptr;
        if (SecItemCopyMatching((__bridge CFDictionaryRef)query, &result) != errSecSuccess) return String();
        NSData *value = CFBridgingRelease(result);
        return String::utf8((const char *)value.bytes, value.length);
    }

    bool write_secret(const String &key, const String &value) {
        CharString bytes = value.utf8();
        NSDictionary *query = keychain_item(key);
        NSDictionary *attributes = @{
            (__bridge id)kSecValueData: [NSData dataWithBytes:bytes.get_data() length:bytes.length()],
            (__bridge id)kSecAttrAccessible: (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        };
        OSStatus result = SecItemUpdate((__bridge CFDictionaryRef)query, (__bridge CFDictionaryRef)attributes);
        if (result == errSecItemNotFound) {
            NSMutableDictionary *item = [query mutableCopy];
            [item addEntriesFromDictionary:attributes];
            result = SecItemAdd((__bridge CFDictionaryRef)item, nullptr);
        }
        return result == errSecSuccess;
    }

    void delete_secret(const String &key) {
        SecItemDelete((__bridge CFDictionaryRef)keychain_item(key));
    }
};

static TuringApple *plugin = nullptr;

// Only an explicit tap authorizes achievement reconciliation. A subsequent
// system account change requires a new tap. Keep the player ID in memory.
static NSString *games_player;
static NSUInteger games_generation;
static bool games_connecting;

bool TuringApple::games_active() {
    GKLocalPlayer *local = GKLocalPlayer.localPlayer;
    return local.isAuthenticated && [games_player isEqualToString:local.gamePlayerID];
}

void TuringApple::games_login() {
    if (games_connecting || !foreground_window()) return;
    games_connecting = true;
    games_player = nil;
    const NSUInteger generation = ++games_generation;
    GKLocalPlayer.localPlayer.authenticateHandler = ^(UIViewController *controller, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!plugin || generation != games_generation) return;
            if (!games_connecting) {
                if (!plugin->games_active()) {
                    games_player = nil;
                    plugin->emit_signal("games_ready", false, Dictionary());
                }
                return;
            }
            UIViewController *parent = foreground_window().rootViewController;
            if (controller && parent && !parent.presentedViewController) {
                [parent presentViewController:controller animated:YES completion:nil];
                return;
            }
            GKLocalPlayer *local = GKLocalPlayer.localPlayer;
            games_connecting = false;
            if (controller || error || !local.isAuthenticated || !local.gamePlayerID.length) {
                plugin->emit_signal("games_ready", false, Dictionary());
                return;
            }
            games_player = [local.gamePlayerID copy];
            [GKAchievement loadAchievementsWithCompletionHandler:^(NSArray<GKAchievement *> *items, NSError *loadError) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (!plugin || generation != games_generation || !plugin->games_active()) return;
                    Dictionary progress;
                    if (!loadError) {
                        for (GKAchievement *item in items) {
                            if (item.identifier.length) progress[String::utf8(item.identifier.UTF8String)] = item.percentComplete;
                        }
                    }
                    plugin->emit_signal("games_ready", true, progress);
                });
            }];
        });
    };
}

void TuringApple::games_show() {
    if (games_active() && !GKAccessPoint.shared.isPresentingGameCenter) {
        [GKAccessPoint.shared triggerAccessPointWithState:GKGameCenterViewControllerStateAchievements handler:^{}];
    }
}

void TuringApple::games_report(const Dictionary &progress) {
    if (!games_active()) {
        emit_signal("games_reported", false);
        return;
    }
    NSMutableArray<GKAchievement *> *batch = [NSMutableArray array];
    const Array keys = progress.keys();
    for (int i = 0; i < keys.size(); ++i) {
        const String key = keys[i];
        NSString *identifier = [NSString stringWithUTF8String:key.utf8().get_data()];
        GKAchievement *item = [[GKAchievement alloc] initWithIdentifier:identifier];
        item.percentComplete = (double)progress[key];
        item.showsCompletionBanner = YES;
        if (item && item.percentComplete > 0 && item.percentComplete <= 100) [batch addObject:item];
    }
    const NSUInteger generation = games_generation;
    [GKAchievement reportAchievements:batch withCompletionHandler:^(NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (plugin && games_generation == generation) plugin->emit_signal("games_reported", !error && plugin->games_active());
        });
    }];
}

@implementation TPAppleRequest
- (ASPresentationAnchor)presentationAnchorForAuthorizationController:(ASAuthorizationController *)controller {
    return self.window;
}

- (void)authorizationController:(ASAuthorizationController *)controller didCompleteWithAuthorization:(ASAuthorization *)auth {
    if (!plugin || controller != request.controller) return;
    ASAuthorizationAppleIDCredential *credential = (ASAuthorizationAppleIDCredential *)auth.credential;
    if (![credential isKindOfClass:ASAuthorizationAppleIDCredential.class] ||
        !credential.identityToken.length || !credential.authorizationCode.length) {
        request = nil;
        plugin->emit_signal("apple_id_token_result", "", "", "Incomplete Apple response.");
        return;
    }
    String token = String::utf8((const char *)credential.identityToken.bytes, credential.identityToken.length);
    String code = String::utf8((const char *)credential.authorizationCode.bytes, credential.authorizationCode.length);
    request = nil;
    plugin->emit_signal("apple_id_token_result", token, code, "");
}

- (void)authorizationController:(ASAuthorizationController *)controller didCompleteWithError:(NSError *)error {
    if (!plugin || controller != request.controller) return;
    request = nil;
    plugin->emit_signal("apple_id_token_result", "", "", "Sign-in cancelled or unavailable.");
}
@end

void init_turing_apple() {
    ClassDB::register_class<TuringApple>();
    plugin = memnew(TuringApple);
    Engine::get_singleton()->add_singleton(Engine::Singleton("TuringApple", plugin));
}

void deinit_turing_apple() {
    request = nil;
    if (games_generation) {
        ++games_generation;
        GKLocalPlayer.localPlayer.authenticateHandler = nil;
        games_player = nil;
        games_connecting = false;
    }
    Engine::get_singleton()->remove_singleton("TuringApple");
    memdelete(plugin);
    plugin = nullptr;
}
