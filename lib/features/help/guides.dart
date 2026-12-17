import 'package:flutter/material.dart';

import '../../core/model/enums.dart';
import '../../shared/widgets/how_to_use.dart';

/// What each "How to use" sheet says. One per tracker type, one per feature page.
const kindGuides = <TrackerKind, HowToUse>{
  TrackerKind.log: HowToUse('How a log works', 'Measure something over time and watch it change.', [
    (Icons.add_rounded, 'Log an entry', 'Fill in what you have. Only required fields must have a value, and any past date works.'),
    (Icons.show_chart_rounded, 'Read the chart', 'Pick a field and a range. Average, lowest and highest follow your choice. Touch the line to see a day. Hold and slide to scan across days.'),
    (Icons.compare_rounded, 'Compare photos', 'With two or more photos, open Photo compare and drag the handle between them.'),
    (Icons.functions_rounded, 'Let it calculate', 'Add a calculated field in Edit tracker, like BMI from weight and height.'),
  ]),
  TrackerKind.momentLog: HowToUse('How a moment log works', 'For things you do now and then. It counts the days since the last time.', [
    (Icons.add_rounded, 'Log each time', 'One entry per time. The count starts again from that day.'),
    (Icons.timeline_rounded, 'See your rhythm', 'After a few entries it shows your usual gap and the shortest one.'),
    (Icons.bar_chart_rounded, 'Read the gaps', 'Touch a bar to see the two dates it runs between. Hold and slide to scan across them.'),
    (Icons.event_rounded, 'Know what is next', 'The next date is a guess from your usual gap. You can turn it off in Edit tracker.'),
    (Icons.notifications_none_rounded, 'Add a reminder', 'A guess never notifies you. Add a reminder from the menu if you want one.'),
  ]),
  TrackerKind.milestone: HowToUse('How a milestone works', 'A day that matters, and everything after it.', [
    (Icons.flag_rounded, 'Set the start date', 'The big number counts every day since then. Change the date in Edit tracker.'),
    (Icons.celebration_rounded, 'Watch for anniversaries', 'Years and round day counts appear under Coming up. Choose which ones in Edit tracker.'),
    (Icons.auto_stories_rounded, 'Add moments', 'Each moment gets its own date, note and photos, and joins the thread.'),
    (Icons.tune_rounded, 'Filter the thread', 'Open See all under Our thread, then the filter, to find moments by words, dates, photos or notes.'),
    (Icons.ios_share_rounded, 'Share a card', 'Make a picture of the count in one of four styles.'),
  ]),
  TrackerKind.counter: HowToUse('How a counter works', 'One tap each time. It starts from zero every midnight.', [
    (Icons.exposure_plus_1_rounded, 'Tap to count', 'The big button adds one step. The minus takes the last tap off.'),
    (Icons.speed_rounded, 'Set a limit or a goal', 'A limit warns you when you reach it. A goal fills up. Both are in Edit tracker.'),
    (Icons.edit_note_rounded, 'Log with a note', 'Use the note button to add a note, or to log for an earlier day.'),
    (Icons.bar_chart_rounded, 'Read the bars', 'Touch a bar to see its day or hour. Hold and slide to scan across them.'),
    (Icons.widgets_rounded, 'Count from your home screen', 'Add a counter widget and tap +1 without opening the app.'),
  ]),
  TrackerKind.abstinence: HowToUse('How a streak works', 'Count the days without something.', [
    (Icons.local_fire_department_rounded, 'Let it run', 'The streak grows by itself each day. You log nothing while it goes well.'),
    (Icons.restart_alt_rounded, 'Mark a slip', 'Tap I slipped and the streak starts again. Your best streak and your total stay.'),
    (Icons.edit_note_rounded, 'Add a slip or a note', 'From the menu you can add a slip on an earlier day, or write down what helped.'),
    (Icons.emoji_events_rounded, 'Aim for the next goal', 'The thread shows how far the next goal is, or your best streak.'),
  ]),
  TrackerKind.countdown: HowToUse('How a countdown works', 'Count the days to a date.', [
    (Icons.event_rounded, 'Set the date', 'Change it any time in Edit tracker. The thread shows how far you have come.'),
    (Icons.checklist_rounded, 'Plan with a checklist', 'Tap Edit beside Checklist to add things to pack or do, then tick them off here.'),
    (Icons.photo_outlined, 'Add photos', 'Tickets, places or plans. They sit with the checklist on the same page.'),
    (Icons.flag_rounded, 'After the day', 'It counts up, with anniversaries. Turn Keep as a milestone off to stop those.'),
  ]),
  TrackerKind.collection: HowToUse('How a collection works', 'A list of things, each with its own details.', [
    (Icons.add_rounded, 'Add an item', 'Tap the plus. Add a cover photo, a status, stars and a note.'),
    (Icons.filter_list_rounded, 'Filter by status', 'Tap a status at the top to see only those items.'),
    (Icons.swap_vert_rounded, 'Sort the list', 'Sort by newest, title, rating or status from the menu.'),
    (Icons.grid_view_rounded, 'Switch the view', 'See a list with details, or a grid of covers.'),
  ]),
  TrackerKind.expiry: HowToUse('How expiry dates work', 'Keep every date that runs out in one place.', [
    (Icons.add_rounded, 'Add an item', 'A passport, a medicine, a policy. Give it a name and the date it runs out.'),
    (Icons.sort_rounded, 'Dates sort themselves', 'Expired items come first, then the ones expiring soon, then the rest.'),
    (Icons.hourglass_bottom_rounded, 'Choose what soon means', 'Set the number of days in Edit tracker.'),
    (Icons.notifications_none_rounded, 'Add a reminder', 'Nothing notifies you by itself. Add a reminder some days before the date from the menu.'),
  ]),
};

const trackersGuide = HowToUse('How trackers work', 'Everything you track, grouped by category.', [
  (Icons.add_rounded, 'Make a tracker', 'Start from a preset or build your own form.'),
  (Icons.touch_app_rounded, 'Press and hold a card', 'Pin it to Home, reorder, lock, archive or delete it.'),
  (Icons.lock_outline_rounded, 'Lock what is private', 'A locked tracker hides its values in lists, widgets and reminders.'),
  (Icons.archive_outlined, 'Archive old ones', 'They leave your lists, and every entry is kept.'),
]);

const newTrackerGuide = HowToUse('How to make a tracker', 'Three steps. You can change almost everything later.', [
  (Icons.auto_awesome_mosaic_rounded, 'Start from a preset', 'Tap one to see its fields. They are only a start, so rename, add or remove any.'),
  (Icons.category_rounded, 'Or pick a type', 'The type decides what the tracker shows, like a chart, a streak or days left.'),
  (Icons.dynamic_form_rounded, 'Build the form', 'Add the fields you want to fill in each time, and drag them into order.'),
]);

const calendarGuide = HowToUse('How the calendar works', 'Every entry from every tracker, by day.', [
  (Icons.calendar_month_rounded, 'Month', 'A darker day has more entries. Tap a day to see them or to log for that day.'),
  (Icons.view_timeline_rounded, 'Timeline', 'The same entries as one long list, newest first.'),
  (Icons.filter_list_rounded, 'Filter', 'Use the chips to show one category.'),
  (Icons.swipe_rounded, 'Move around', 'Swipe for the next month, or jump to any month from the menu.'),
]);

const insightsGuide = HowToUse('How insights work', 'What your entries say when you put them together.', [
  (Icons.grid_on_rounded, 'Consistency', 'A darker square is a day with more entries. Touch one to see its date.'),
  (Icons.trending_up_rounded, 'Biggest changes', 'The values that moved most in the range you picked. Touch one to open its tracker.'),
  (Icons.local_fire_department_rounded, 'Streaks', 'Your current streaks, with the best ones marked.'),
  (Icons.lock_outline_rounded, 'Locked trackers', 'They are left out of everything on this page.'),
]);

const remindersGuide = HowToUse('How reminders work', 'You choose when. Nothing is scheduled unless you add it.', [
  (Icons.add_alarm_rounded, 'Add a reminder', 'Pick a time and how often. A tracker can have more than one.'),
  (Icons.toggle_on_rounded, 'Pause it', 'Turn a reminder off to keep it for later.'),
  (Icons.schedule_rounded, 'About the time', 'Android may deliver it a little late when the phone is idle, to save battery.'),
  (Icons.lock_outline_rounded, 'Locked trackers', 'The reminder never shows the name or the values.'),
]);

const widgetsGuide = HowToUse('How widgets work', 'Put a tracker on your home screen.', [
  (Icons.widgets_rounded, 'Pick a widget', 'Each one shows your own numbers. Tap plus to place it as it is.'),
  (Icons.palette_outlined, 'Change it first', 'Tap the card to choose the tracker and the style.'),
  (Icons.add_to_home_screen_rounded, 'Place it', 'Android asks where to put it.'),
  (Icons.open_in_full_rounded, 'Resize it', 'Press and hold the widget on your home screen, then drag its edges.'),
]);

const backupGuide = HowToUse('How backup works', 'Lachesis has no cloud, so your backup is a file you keep.', [
  (Icons.save_alt_rounded, 'Back up', 'Saves everything, with photos, in one zip file. Put it somewhere safe, away from this phone.'),
  (Icons.settings_backup_restore_rounded, 'Restore', 'Pick the zip. You see what is inside first. It replaces everything on this phone.'),
  (Icons.table_chart_outlined, 'Export CSV', 'One tracker as a table you can open in a spreadsheet. A CSV cannot be restored.'),
]);

const entriesGuide = HowToUse('How entries work', 'Every entry of this tracker, newest first.', [
  (Icons.tune_rounded, 'Filter', 'Narrow the list by words, dates, photos, notes and tags. The badge counts the filters on.'),
  (Icons.delete_outline_rounded, 'Delete', 'Swipe an entry to the left, or press and hold it.'),
  (Icons.photo_library_outlined, 'List and Photos', 'When an entry has photos, switch between the list and a grid of the pictures.'),
]);

const compareGuide = HowToUse('How compare works', 'Two photos of the same field, side by side.', [
  (Icons.photo_outlined, 'Pick two', 'Tap Before and After to choose a photo from each day.'),
  (Icons.date_range_rounded, 'See the gap', 'The days between the two photos show underneath.'),
]);

const archivedGuide = HowToUse('How archived trackers work', 'Put a tracker away without losing it.', [
  (Icons.inventory_2_outlined, 'Kept safe', 'Entries and photos stay. The tracker leaves Home, Calendar and Insights.'),
  (Icons.unarchive_rounded, 'Restore', 'Tap Restore and it comes back as it was.'),
]);

const shareGuide = HowToUse('How sharing works', 'Turn a tracker into a picture.', [
  (Icons.palette_outlined, 'Design and colour', 'Pick one of the designs and a colour. The card updates as you choose.'),
  (Icons.visibility_outlined, 'Show', 'Switch values, dates, the tracker name and the app name on or off.'),
  (Icons.ios_share_rounded, 'Save or share', 'Save the image to your phone, or send it to another app.'),
]);

const comingUpGuide = HowToUse('How coming up works', 'What is due next, across every tracker.', [
  (Icons.event_rounded, 'Due soon', 'Predictions, expiries and countdowns, nearest first.'),
  (Icons.notifications_rounded, 'Reminders today', 'The reminders you added that are still to come today.'),
]);

const sampleGuide = HowToUse('How sample data works', 'A few made-up trackers so you can try the app.', [
  (Icons.science_outlined, 'Load', 'Adds example trackers with entries. They are marked as samples.'),
  (Icons.delete_sweep_outlined, 'Remove', 'Deletes only the samples. Your own trackers stay.'),
  (Icons.notifications_off_outlined, 'No reminders', 'Samples never schedule a reminder.'),
]);

const searchGuide = HowToUse('How search works', 'Find a tracker or an old note.', [
  (Icons.search_rounded, 'Trackers', 'Type part of a name to find a tracker.'),
  (Icons.notes_rounded, 'Notes', 'Words from entry notes find the entries, in every tracker that is not locked.'),
  (Icons.add_rounded, 'Make it', 'No tracker with that name? Create it from the search.'),
]);

const photoStorageGuide = HowToUse('How photo storage works', 'See what your photos take up.', [
  (Icons.photo_size_select_large_rounded, 'Keep originals', 'On keeps photos as taken. Off compresses new ones to about 400 KB.'),
  (Icons.format_list_numbered_rounded, 'By tracker', 'Shows how many photos each tracker holds.'),
]);
