/// SharedPreferences keys, one place. Backup copies [kBackedUpPrefs].
const kPrefUserName = 'lachesis_user_name';
const kPrefOnboarded = 'lachesis_onboarded';

/// int: 0 system, 1 light, 2 dark.
const kPrefThemeMode = 'lachesis_theme_mode';
const kPrefPureBlack = 'lachesis_pure_black';

/// String: a ThemeFamily name.
const kPrefThemeFamily = 'lachesis_theme_family';
const kPrefExpressive = 'lachesis_expressive';
const kPrefWallpaper = 'lachesis_wallpaper';

/// int: the last wallpaper colour Android gave, so the first frame has it.
const kPrefWallpaperSeed = 'lachesis_wallpaper_seed';
const kPrefReduceMotion = 'lachesis_reduce_motion';

/// int: UnitSystem index, 0 metric, 1 imperial.
const kPrefUnitSystem = 'lachesis_unit_system';
const kPrefKeepOriginals = 'lachesis_keep_originals';
const kPrefVibrate = 'lachesis_vibrate';
const kPrefAppLock = 'lachesis_app_lock';
const kPrefHideInRecents = 'lachesis_hide_in_recents';

/// int: epoch ms of the last export.
const kPrefLastBackup = 'lachesis_last_backup';

/// int: last finished step of database/migrations.dart.
const kPrefDataVersion = 'lachesis_data_version';

/// Settings that travel in a backup. Not the lock, the last backup time or the data version.
const kBackedUpPrefs = [
  kPrefUserName,
  kPrefOnboarded,
  kPrefThemeMode,
  kPrefPureBlack,
  kPrefThemeFamily,
  kPrefExpressive,
  kPrefReduceMotion,
  kPrefUnitSystem,
  kPrefKeepOriginals,
  kPrefVibrate,
  kPrefHideInRecents,
];
