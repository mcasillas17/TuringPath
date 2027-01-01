"""Packaging policy tests, using only synthetic client settings."""
import json
import tempfile
import unittest
from pathlib import Path

from tools import package


class SafeStaging(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.src = Path(temp.name)
        self.out = self.src / "out"
        self.out.mkdir()
        (self.src / "core").mkdir()
        (self.src / "core/achievements.gd").write_text('{"id": "first_walk"}')
        self.config = {
            "supabase_url": "https://test.invalid",
            "supabase_publishable_key": "sb_publishable_" + "x" * 30,
            "google_web_client_id": "1-test.apps.googleusercontent.com",
            "achievement_ids": {"android": {"first_walk": "good"}},
            "apple_sign_in": True,
        }

    def write(self, **changes):
        (self.src / "connected_play.json").write_text(json.dumps(self.config | changes))

    def test_public_settings_only(self):
        for extra in [
            {"service_role": "secret"}, {"supabase_url": "http://test.invalid"},
            {"supabase_url": "https://token@test.invalid"},
            {"supabase_publishable_key": "sb_secret_" + "x" * 30},
            {"privacy_url": "https://test.invalid/?token=x"},
            {"achievement_ids": {"android": {"first_walk": "sb_secret_test"}}},
            {"achievement_ids": {"android": {"unknown": "token"}}},
            {"apple_sign_in": "true"},
        ]:
            with self.subTest(fields=list(extra)):
                self.write(**extra)
                with self.assertRaises(SystemExit):
                    package.public_config(self.src)

    def test_missing_plugin_and_invalid_ids_fail_closed(self):
        self.write()
        self.assertEqual(self.config, package.public_config(self.src))
        for platform, app_id in [("android", "invalid"), ("android", "123"), ("ios", "")]:
            with self.assertRaises(SystemExit):
                package.stage_connected(self.src, self.out, platform, app_id)
        self.assertFalse((self.out / "connected_play.json").exists())

    def test_debug_playtest_stages_an_updatable_offline_package(self):
        package.stage(package.ROOT, self.out, playtest_build=14, version_name="1.1.0-debug", android_signed=False)
        options = (self.out / "export_presets.cfg").read_text().split("[preset.1.options]")[1].split("[preset.2]")[0]
        for line in ('package/unique_name="org.turingpath.game.playtest"', 'version/code=14',
                     'version/name="1.1.0-debug"', 'package/signed=false', 'permissions/internet=false'):
            self.assertIn(line, options.splitlines())
        self.assertFalse((self.out / "connected_play.json").exists())

    def test_offline_package(self):
        # Inspect only the package contents. This test does not require a local config.
        files = package.stage(package.ROOT, self.out)
        self.assertIn("art/music/home.ogg", files)
        self.assertFalse((self.out / "connected_play.json").exists())
        self.assertFalse((self.out / "addons").exists())
        for asset in ["ui/app_shell.tscn", "game/board_view.tscn", "art/crossings.png",
                      "shaders/water_ripple.gdshader", "art/type/Nunito-Bold.ttf",
                      "audio/default_bus_layout.tres", "services/apple_sign_in.gd"]:
            self.assertTrue((self.out / asset).is_file(), asset)


if __name__ == "__main__":
    unittest.main()
