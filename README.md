# WordLog

A native macOS (SwiftUI) word-of-the-day journal that lives in your menu bar.

- **Log one word or phrase a day.** The meaning is filled in from the built-in macOS Dictionary, and you can add an example sentence.
- **Extra words:** add as many more words or phrases each day as you like. Type them on the Today screen, in the menu bar, or straight into any reminder notification.
- **Reminders every 30 minutes,** rotating through today's word and your extras, inside your active hours (default 08:00–22:00).
- **Resurfacing:** 4 past words a day appear at random times, spread across the day.
- **8 PM nudge** if you haven't logged a word yet. Type your word into the notification to save it.
- **Archive by month,** with a calendar where you can fill in missed days, plus search across all words.
- **Daily suggestion:** each day an everyday word or phrase from a built-in deck of 200+, such as *touch base*, *caveat* or *pragmatic*. It shows on the Today screen and arrives as a morning notification. Save it to your collection or make it today's word. It never suggests something you already have.
- **Library:** separate sections for **Proverbs & Idioms** and **Workplace** phrases and conversation starters. Each has its own page, its own reminders (3 a day by default, adjustable), built-in ideas you can add with one click, and quick capture from the menu bar.
- Streaks, pronunciation, and "Pause for today" on reminders.

## Build & install

Needs only the Xcode Command Line Tools (macOS 15+).

```bash
./scripts/build.sh            # → build/WordLog.app
./scripts/build.sh --install  # copy to /Applications and launch
```

Install to `/Applications`: on first run there, WordLog turns on "Open at login" so reminders keep arriving after a restart.

Your data is a plain JSON file: `~/Library/Application Support/WordLog/entries.json`.

## How the reminders work

macOS allows at most 64 pending notifications per app, so WordLog schedules only today and tomorrow. It rebuilds that schedule when it launches, whenever you add or edit a word, when the Mac wakes, at midnight, and every 20 minutes.
