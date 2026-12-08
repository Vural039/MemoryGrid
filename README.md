# MemoryGrid

A memory game built with Flutter. A pattern of colored shapes appears on a grid for a few seconds; you then rebuild it from memory by tapping blocks into a queue and placing them on the grid.





https://github.com/user-attachments/assets/c5bd9188-8684-4721-a1cb-f4e85d956553





## How it plays

1. **Memorize** – the pattern is shown for 3–5 seconds, depending on grid size.
2. **Recall** – the pattern is hidden and its blocks appear, shuffled, in a tray. Tap blocks to add them to the queue, then tap a grid cell to place the block at the front of the queue.
3. A correct placement extends your combo; each step multiplies the points for a tile (10 base) by 1.2, up to 5x.
4. A wrong placement breaks the combo and costs a life. You have 5 lives per level; losing all of them ends the game.
5. Completing the pattern starts the next level.

The game is tap-only, with no drag and drop. The high score and a short record of each game (score, level, start time, duration, how it ended) are saved on the device. An account (username and password) is optional and the game works offline. When signed in, game records are sent to the server as soon as there is a connection; games played without an account go to the first account that signs in on the device. The times at which signed-in players use the app are recorded as well, to learn when and how long it is played. Signed-in players can also see the weekly and all-time leaderboard and send feedback.

## Difficulty

| What | Rule |
| --- | --- |
| Grid size | 2×2 for levels 1–3, then 3×3, 4×4, 5×5, 6×6 for levels 4–7. From there it grows by one at levels 8, 13, 21 and 34, ending at 10×10. |
| Pattern size | Level + 1 tiles, capped at half of the grid. |
| Colors | Starts with 3, adds one every 3 levels, up to 6. |
| Shapes | Squares only until level 10; circles from level 11; triangles from level 14. |
| Fake blocks | One distractor block in the tray from level 6, two from level 10. |

## Screenshot blocking

While the pattern is visible, screenshots and screen recording are blocked through a small platform channel (`com.memorygrid/security`):

- **Android** – sets `FLAG_SECURE` on the window ([MainActivity.kt](android/app/src/main/kotlin/com/memorygrid/memory_grid/MainActivity.kt)).

## Project structure

`GameManager` is a `ChangeNotifier` that holds the game phase and coordinates the other systems; the UI rebuilds through `ListenableBuilder`.

```
lib/
├── core/
│   ├── app_info.dart          # Platform and app version
│   ├── game_record.dart       # Summary of one game
│   ├── session_record.dart    # One period of using the app
│   ├── shapes.dart            # Shape interface and painters (square, circle, triangle)
│   ├── leaderboard_entry.dart # One row of the leaderboard
│   ├── supabase_config.dart   # Supabase URL and public key
│   ├── tile_element.dart      # A block: shape + color
│   └── tile_model.dart        # A grid cell: expected element and placed element
├── screens/
│   ├── account_screen.dart    # Sign in, sign up, sign out
│   ├── feedback_screen.dart   # Message to the developer
│   ├── game_screen.dart       # The game itself
│   ├── how_to_play.dart       # Rules
│   ├── leaderboard_screen.dart # Weekly and all-time best scores
│   └── main_menu.dart         # Menu and high score
├── systems/
│   ├── account_manager.dart   # Player account (Supabase Auth)
│   ├── database_errors.dart   # Which database errors are permanent
│   ├── feedback_api.dart      # Sends feedback
│   ├── game_api.dart          # Database calls for games and the leaderboard
│   ├── game_manager.dart      # Game phases and coordination
│   ├── game_recorder.dart     # Game record storage (SharedPreferences)
│   ├── game_sync.dart         # Sends games, keeps the high score per account
│   ├── grid_system.dart       # Pattern generation and completion check
│   ├── inventory_system.dart  # Block tray
│   ├── level_system.dart      # Difficulty rules
│   ├── online_services.dart   # Everything that needs the server
│   ├── points_system.dart     # Score and combo
│   ├── queue_system.dart      # Placement queue (FIFO)
│   ├── score_manager.dart     # High score storage (SharedPreferences)
│   ├── security_system.dart   # Screenshot blocking channel
│   ├── session_api.dart       # Database calls for sessions
│   ├── session_tracker.dart   # Records when the app is used
│   └── sync_loop.dart         # Runs and repeats sending to the server
└── widgets/                   # Grid, tray, queue, hearts, header, dialogs
```

## Backend

Accounts, game records, sessions, the leaderboard and feedback use [Supabase](https://supabase.com). The database schema is in [supabase/migrations](supabase/migrations); run the files in order in the SQL editor, then [smoke_test.sql](supabase/tests/smoke_test.sql) to check the result. To use your own project, change [supabase_config.dart](lib/core/supabase_config.dart) and turn off "Confirm email" in the email provider settings: usernames are mapped to addresses that cannot receive mail.

When scoring or level rules change, increase `GameRecorder.rulesVersion` and add a migration with the new rules.

## Logo

The logo and every app icon are drawn by [generate_icons.py](tool/generate_icons.py) (needs Python and Pillow). To change the logo, edit that script and run it again instead of editing the PNG files.

## Running

Requires Flutter with Dart 3.11.5 or newer.

```bash
git clone https://github.com/Vural039/MemoryGrid.git
cd MemoryGrid
flutter pub get
flutter run
```

Tests:

```bash
flutter test
```

## About

The game design and system breakdown are my own. The code was written with AI assistance; I directed the work, ran the tests and reviewed the result.
