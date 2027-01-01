extends "res://services/platform_games.gd"

## Graceful no-op implementation used on macOS, desktop editors, headless test
## suites, and builds exported without native platform game plugins.

func provider_name() -> String:
	return "none"

func is_available() -> bool:
	return false

func is_signed_in() -> bool:
	return false
