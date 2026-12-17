// Copyright (C) 2026 Afonso Barracha
//
// This file is part of My Fitness Tale.
//
// My Fitness Tale is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// My Fitness Tale is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with My Fitness Tale.  If not, see <https://www.gnu.org/licenses/>.

import '../../utils/errors.dart';

enum CreatedBy {
  user("user"),
  system("system");

  final String value;

  const CreatedBy(this.value);

  static CreatedBy fromValue(String v) => switch (v) {
    "user" => CreatedBy.user,
    "system" => CreatedBy.system,
    _ => CreatedBy.user,
  };
}

enum EditorType {
  basic("basic"),
  advanced("advanced"),
  cardio("cardio");

  final String value;

  const EditorType(this.value);

  static EditorType fromValue(String v) => switch (v) {
    "basic" => EditorType.basic,
    "advanced" => EditorType.advanced,
    "cardio" => EditorType.cardio,
    _ => EditorType.basic,
  };
}

enum MuscleGroup {
  full("full"),
  push("push"),
  pull("pull"),
  legs("legs"),
  core("core");

  final String value;

  const MuscleGroup(this.value);

  static MuscleGroup fromValue(String v) => switch (v) {
    "full" => MuscleGroup.full,
    "push" => MuscleGroup.push,
    "pull" => MuscleGroup.pull,
    "legs" => MuscleGroup.legs,
    "core" => MuscleGroup.core,
    _ => MuscleGroup.full,
  };
}

enum Muscle {
  chest("chest"),
  upperChest("upper_chest"),
  lowerChest("lower_chest"),
  innerChest("inner_chest"),
  shoulders("shoulders"),
  frontDelts("front_delts"),
  sideDelts("side_delts"),
  rearDelts("rear_delts"),
  triceps("triceps"),
  neck("neck"),
  trapezius("trapezius"),
  upperTrapezius("upper_trapezius"),
  middleTrapezius("middle_trapezius"),
  lowerTrapezius("lower_trapezius"),
  rhomboids("rhomboids"),
  lats("lats"),
  biceps("biceps"),
  brachialis("brachialis"),
  forearms("forearms"),
  quadriceps("quadriceps"),
  hamstrings("hamstrings"),
  glutes("glutes"),
  calves("calves"),
  tibialis("tibialis"),
  adductors("adductors"),
  abdominals("abdominals"),
  upperAbs("upper_abs"),
  lowerAbs("lower_abs"),
  obliques("obliques"),
  lowerBack("lower_back");

  final String value;

  const Muscle(this.value);

  static Muscle fromValue(String v) => switch (v) {
    "chest" => Muscle.chest,
    "upper_chest" => Muscle.upperChest,
    "lower_chest" => Muscle.lowerChest,
    "inner_chest" => Muscle.innerChest,
    "shoulders" => Muscle.shoulders,
    "front_delts" => Muscle.frontDelts,
    "side_delts" => Muscle.sideDelts,
    "rear_delts" => Muscle.rearDelts,
    "triceps" => Muscle.triceps,
    "neck" => Muscle.neck,
    "trapezius" => Muscle.trapezius,
    "upper_trapezius" => Muscle.upperTrapezius,
    "middle_trapezius" => Muscle.middleTrapezius,
    "lower_trapezius" => Muscle.lowerTrapezius,
    "rhomboids" => Muscle.rhomboids,
    "lats" => Muscle.lats,
    "biceps" => Muscle.biceps,
    "brachialis" => Muscle.brachialis,
    "forearms" => Muscle.forearms,
    "quadriceps" => Muscle.quadriceps,
    "hamstrings" => Muscle.hamstrings,
    "glutes" => Muscle.glutes,
    "calves" => Muscle.calves,
    "tibialis" => Muscle.tibialis,
    "adductors" => Muscle.adductors,
    "abdominals" => Muscle.abdominals,
    "upper_abs" => Muscle.upperAbs,
    "lower_abs" => Muscle.lowerAbs,
    "obliques" => Muscle.obliques,
    "lower_back" => Muscle.lowerBack,
    _ => Muscle.chest,
  };

  static Set<Muscle> fromMuscleGroup(MuscleGroup mg) => switch (mg) {
    MuscleGroup.full => Muscle.values.toSet(),
    MuscleGroup.push => {
      Muscle.chest,
      Muscle.upperChest,
      Muscle.lowerChest,
      Muscle.upperTrapezius,
      Muscle.innerChest,
      Muscle.shoulders,
      Muscle.frontDelts,
      Muscle.sideDelts,
      Muscle.triceps,
    },
    MuscleGroup.pull => {
      Muscle.rearDelts,
      Muscle.neck,
      Muscle.trapezius,
      Muscle.upperTrapezius,
      Muscle.middleTrapezius,
      Muscle.lowerTrapezius,
      Muscle.rhomboids,
      Muscle.lats,
      Muscle.biceps,
      Muscle.brachialis,
      Muscle.forearms,
    },
    MuscleGroup.legs => {
      Muscle.quadriceps,
      Muscle.hamstrings,
      Muscle.glutes,
      Muscle.calves,
      Muscle.tibialis,
      Muscle.adductors,
    },
    MuscleGroup.core => {
      Muscle.abdominals,
      Muscle.upperAbs,
      Muscle.lowerAbs,
      Muscle.obliques,
      Muscle.lowerBack,
    },
  };
}

enum Gender {
  male("male"),
  female("female"),
  other("other");

  final String value;

  const Gender(this.value);

  static Gender fromValue(String v) => switch (v) {
    "male" => Gender.male,
    "female" => Gender.female,
    "other" => Gender.other,
    _ => Gender.other,
  };
}

enum Units {
  metric("metric"),
  imperial("imperial");

  final String value;

  const Units(this.value);

  static Units fromValue(String v) => switch (v) {
    "metric" => Units.metric,
    "imperial" => Units.imperial,
    _ => Units.metric,
  };
}

enum ThemeType {
  system("system"),
  light("light"),
  dark("dark");

  final String value;

  const ThemeType(this.value);

  static ThemeType fromValue(String v) => switch (v) {
    "system" => ThemeType.system,
    "light" => ThemeType.light,
    "dark" => ThemeType.dark,
    _ => ThemeType.system,
  };
}

enum VideoPlatform {
  youtube('youtube'),
  vimeo('vimeo'),
  facebook('facebook'),
  tiktok('tiktok'),
  instagram('instagram'),
  dailymotion('dailymotion'),
  assets('assets'),
  files('files'),
  custom('custom');

  final String value;

  const VideoPlatform(this.value);

  static VideoPlatform fromValue(String v) => switch (v) {
    'youtube' => VideoPlatform.youtube,
    'vimeo' => VideoPlatform.vimeo,
    'facebook' => VideoPlatform.facebook,
    'tiktok' => VideoPlatform.tiktok,
    'instagram' => VideoPlatform.instagram,
    'dailymotion' => VideoPlatform.dailymotion,
    'assets' => VideoPlatform.assets,
    'files' => VideoPlatform.files,
    'custom' => VideoPlatform.custom,
    _ => VideoPlatform.youtube,
  };

  static const List<VideoPlatform> supportedVideoPlatforms = [
    VideoPlatform.youtube,
  ];
}

enum PictureStorage {
  assets("assets"),
  files("files"),
  network("network");

  final String value;

  const PictureStorage(this.value);

  static PictureStorage fromValue(String v) => switch (v) {
    "assets" => PictureStorage.assets,
    "files" => PictureStorage.files,
    "network" => PictureStorage.network,
    _ => PictureStorage.files,
  };
}

enum Difficulty {
  beginner(1),
  beginnerIntermediate(2),
  intermediate(3),
  intermediateAdvanced(4),
  advanced(5);

  final int value;

  const Difficulty(this.value);

  static Difficulty fromValue(int v) => switch (v) {
    1 => Difficulty.beginner,
    2 => Difficulty.beginnerIntermediate,
    3 => Difficulty.intermediate,
    4 => Difficulty.intermediateAdvanced,
    5 => Difficulty.advanced,
    _ => Difficulty.beginner,
  };
}

enum WorkoutTimeOfDay {
  anytime("anytime"),
  morning("morning"),
  afternoon("afternoon"),
  evening("evening"),
  night("night");

  final String value;

  const WorkoutTimeOfDay(this.value);

  static WorkoutTimeOfDay fromValue(String v) => switch (v) {
    "anytime" => WorkoutTimeOfDay.anytime,
    "morning" => WorkoutTimeOfDay.morning,
    "afternoon" => WorkoutTimeOfDay.afternoon,
    "evening" => WorkoutTimeOfDay.evening,
    "night" => WorkoutTimeOfDay.night,
    _ => WorkoutTimeOfDay.anytime,
  };
}

enum SetUpStatus {
  notStarted("not_started"),
  skipped("skipped"),
  completed("completed");

  final String value;

  const SetUpStatus(this.value);

  static SetUpStatus fromValue(String v) => switch (v) {
    "not_started" => SetUpStatus.notStarted,
    "skipped" => SetUpStatus.skipped,
    "completed" => SetUpStatus.completed,
    _ => SetUpStatus.notStarted,
  };
}

enum ProgressStatus {
  inProgress("in_progress"),
  completed("completed"),
  skipped("skipped"),
  abandoned("abandoned");

  final String value;

  const ProgressStatus(this.value);

  /// Whether this status resolves completion of a parent day, week, or plan
  /// and allows bonus optional workouts on finished plans.
  bool get isResolved => this == completed || this == skipped;

  /// Whether this status is a terminal outcome for advancing schedule progress
  /// and detecting finished workout slots.
  bool get isFinished => isResolved || this == abandoned;

  static ProgressStatus fromValue(String v) => switch (v) {
    "in_progress" => ProgressStatus.inProgress,
    "completed" => ProgressStatus.completed,
    "skipped" => ProgressStatus.skipped,
    "abandoned" => ProgressStatus.abandoned,
    _ => ProgressStatus.inProgress,
  };
}

enum WeightGoalPhase {
  bulk("bulk"),
  cut("cut"),
  maintain("maintain");

  final String value;

  const WeightGoalPhase(this.value);

  static WeightGoalPhase fromValue(String v) => switch (v) {
    "bulk" => WeightGoalPhase.bulk,
    "cut" => WeightGoalPhase.cut,
    "maintain" => WeightGoalPhase.maintain,
    _ => WeightGoalPhase.bulk,
  };
}

enum WorkoutPhase {
  endurance("endurance"),
  hypertrophy("hypertrophy"),
  maxStrength("max_strength"),
  power("power");

  final String value;

  const WorkoutPhase(this.value);

  static WorkoutPhase fromValue(String v) => switch (v) {
    "endurance" => WorkoutPhase.endurance,
    "hypertrophy" => WorkoutPhase.hypertrophy,
    "max_strength" => WorkoutPhase.maxStrength,
    "power" => WorkoutPhase.power,
    _ => WorkoutPhase.endurance,
  };
}

enum WorkoutSetExerciseDifficultyType {
  rir("RIR"),
  rpe("RPE"),
  rmp("RMP");

  final String value;

  const WorkoutSetExerciseDifficultyType(this.value);

  static WorkoutSetExerciseDifficultyType fromValue(String v) => switch (v) {
    "RIR" => WorkoutSetExerciseDifficultyType.rir,
    "RPE" => WorkoutSetExerciseDifficultyType.rpe,
    "RMP" => WorkoutSetExerciseDifficultyType.rmp,
    _ => WorkoutSetExerciseDifficultyType.rir,
  };

  int get maxValue {
    switch (this) {
      case WorkoutSetExerciseDifficultyType.rir:
        return 5;
      case WorkoutSetExerciseDifficultyType.rpe:
        return 10;
      case WorkoutSetExerciseDifficultyType.rmp:
        return 100;
    }
  }

  int get minValue {
    switch (this) {
      case WorkoutSetExerciseDifficultyType.rir:
        return 0;
      case WorkoutSetExerciseDifficultyType.rpe:
        return 1;
      case WorkoutSetExerciseDifficultyType.rmp:
        return 50;
    }
  }

  int get defaultValue {
    switch (this) {
      case WorkoutSetExerciseDifficultyType.rir:
        return 2;
      case WorkoutSetExerciseDifficultyType.rpe:
        return 8;
      case WorkoutSetExerciseDifficultyType.rmp:
        return 75;
    }
  }
}

enum WorkoutSetType {
  standard("standard"),
  drop("drop"),
  superSet("super"),
  giant("giant"),
  pyramid("pyramid"),
  circuit("circuit");

  final String value;

  const WorkoutSetType(this.value);

  /// Whether all exercise steps in this set share one primary exercise and
  /// alternative list (drop sets and pyramid sets).
  bool get sharesSingleExercise => this == drop || this == pyramid;

  static WorkoutSetType fromValue(String v) => switch (v) {
    "standard" => WorkoutSetType.standard,
    "drop" => WorkoutSetType.drop,
    "super" => WorkoutSetType.superSet,
    "giant" => WorkoutSetType.giant,
    "pyramid" => WorkoutSetType.pyramid,
    "circuit" => WorkoutSetType.circuit,
    _ => WorkoutSetType.standard,
  };
}

enum WorkoutPlanScheduleType {
  fixed("fixed"),
  moving("moving");

  final String value;

  const WorkoutPlanScheduleType(this.value);

  bool get isMoving => this == moving;

  static WorkoutPlanScheduleType fromValue(String? v) =>
      WorkoutPlanScheduleType.values.firstWhere(
        (t) => t.value == v,
        orElse: () => WorkoutPlanScheduleType.fixed,
      );
}

enum WorkoutPlanWeekScheduleMode {
  automatic("automatic"),
  hybrid("hybrid"),
  manual("manual"),
  moving("moving");

  final String value;

  const WorkoutPlanWeekScheduleMode(this.value);

  bool get isMoving => this == moving;

  static WorkoutPlanWeekScheduleMode fromValue(String v) => switch (v) {
    "automatic" => WorkoutPlanWeekScheduleMode.automatic,
    "hybrid" => WorkoutPlanWeekScheduleMode.hybrid,
    "manual" => WorkoutPlanWeekScheduleMode.manual,
    "moving" => WorkoutPlanWeekScheduleMode.moving,
    _ => WorkoutPlanWeekScheduleMode.automatic,
  };
}

enum ReminderSchedule {
  daily("daily"),
  weekly("weekly"),
  monthly("monthly");

  final String value;

  const ReminderSchedule(this.value);

  static ReminderSchedule fromValue(String v) => switch (v) {
    "daily" => ReminderSchedule.daily,
    "weekly" => ReminderSchedule.weekly,
    "monthly" => ReminderSchedule.monthly,
    _ => ReminderSchedule.daily,
  };
}

enum DayOfWeek {
  monday(1),
  tuesday(2),
  wednesday(3),
  thursday(4),
  friday(5),
  saturday(6),
  sunday(7);

  final int value;

  const DayOfWeek(this.value);

  static DayOfWeek? tryFromValue(int v) {
    for (final d in DayOfWeek.values) {
      if (d.value == v) return d;
    }
    return null;
  }

  static DayOfWeek fromValue(int v) => tryFromValue(v) ?? DayOfWeek.monday;

  static DayOfWeek fromDateTime(DateTime dateTime) =>
      fromValue(dateTime.weekday);
}

enum FoodCategory {
  meatAndPoultry("meat_and_poultry"),
  fishAndSeafood("fish_and_seafood"),
  dairyAndEggs("dairy_and_eggs"),
  grainsAndCereals("grains_and_cereals"),
  fruits("fruits"),
  vegetables("vegetables"),
  legumes("legumes"),
  nutsAndSeeds("nuts_and_seeds"),
  fatsAndOils("fats_and_oils"),
  supplements("supplements"),
  beverages("beverages"),
  snacksAndSweets("snacks_and_sweets"),
  preparedMeals("prepared_meals"),
  other("other");

  final String value;

  const FoodCategory(this.value);

  static FoodCategory fromValue(String v) => switch (v) {
    "meat_and_poultry" => FoodCategory.meatAndPoultry,
    "fish_and_seafood" => FoodCategory.fishAndSeafood,
    "dairy_and_eggs" => FoodCategory.dairyAndEggs,
    "grains_and_cereals" => FoodCategory.grainsAndCereals,
    "fruits" => FoodCategory.fruits,
    "vegetables" => FoodCategory.vegetables,
    "legumes" => FoodCategory.legumes,
    "nuts_and_seeds" => FoodCategory.nutsAndSeeds,
    "fats_and_oils" => FoodCategory.fatsAndOils,
    "supplements" => FoodCategory.supplements,
    "beverages" => FoodCategory.beverages,
    "snacks_and_sweets" => FoodCategory.snacksAndSweets,
    "prepared_meals" => FoodCategory.preparedMeals,
    "other" => FoodCategory.other,
    _ => FoodCategory.other,
  };
}

enum MealType {
  breakfast("breakfast"),
  lunch("lunch"),
  dinner("dinner"),
  snack("snack");

  final String value;

  const MealType(this.value);

  static MealType fromValue(String v) => switch (v) {
    "breakfast" => MealType.breakfast,
    "lunch" => MealType.lunch,
    "dinner" => MealType.dinner,
    "snack" => MealType.snack,
    _ => MealType.snack,
  };
}

enum MacroGoalType {
  flat("flat"),
  calorieCycling("calorie_cycling");

  final String value;

  const MacroGoalType(this.value);

  static MacroGoalType fromValue(String v) => switch (v) {
    "flat" => MacroGoalType.flat,
    "calorie_cycling" => MacroGoalType.calorieCycling,
    _ => MacroGoalType.flat,
  };
}

enum BackupProvider {
  googleDrive("google_drive"),
  iCloud("icloud"),
  oneDrive("one_drive"),
  localFile("local_file"),
  myFitnessTale("my_fitness_tale");

  final String value;

  const BackupProvider(this.value);

  bool get isCloudProvider =>
      this == BackupProvider.googleDrive || this == BackupProvider.iCloud;

  String get displayName => switch (this) {
    BackupProvider.googleDrive => 'Google Drive',
    BackupProvider.iCloud => 'iCloud',
    BackupProvider.localFile => 'Local File',
    BackupProvider.oneDrive => 'OneDrive',
    BackupProvider.myFitnessTale => 'My Fitness Tale',
  };

  static BackupProvider defaultForIos(bool isIos) =>
      isIos ? BackupProvider.iCloud : BackupProvider.googleDrive;

  static List<BackupProvider> supportedValuesForIos(bool isIos) => isIos
      ? const [BackupProvider.iCloud, BackupProvider.localFile]
      : const [BackupProvider.googleDrive, BackupProvider.localFile];

  static BackupProvider fromValue(String v) => switch (v) {
    "google_drive" => BackupProvider.googleDrive,
    "icloud" => BackupProvider.iCloud,
    "one_drive" => BackupProvider.oneDrive,
    "local_file" => BackupProvider.localFile,
    "my_fitness_tale" => BackupProvider.myFitnessTale,
    _ => BackupProvider.googleDrive,
  };

  static List<BackupProvider> supportedValues() => [
    BackupProvider.googleDrive,
    BackupProvider.iCloud,
    BackupProvider.localFile,
  ];
}

enum BackupSchedule {
  daily("daily"),
  weekly("weekly"),
  monthly("monthly");

  final String value;

  const BackupSchedule(this.value);

  Duration get interval => switch (this) {
    BackupSchedule.daily => const Duration(hours: 24),
    BackupSchedule.weekly => const Duration(days: 7),
    BackupSchedule.monthly => const Duration(days: 30),
  };

  int get intervalSeconds => interval.inSeconds;

  String get displayName => switch (this) {
    BackupSchedule.daily => 'Daily',
    BackupSchedule.weekly => 'Weekly',
    BackupSchedule.monthly => 'Monthly',
  };

  static BackupSchedule fromValue(String v) => switch (v) {
    "daily" => BackupSchedule.daily,
    "weekly" => BackupSchedule.weekly,
    "monthly" => BackupSchedule.monthly,
    _ => BackupSchedule.daily,
  };
}

enum BackupRunStatus {
  inProgress("in_progress"),
  completed("completed"),
  failed("failed");

  final String value;

  const BackupRunStatus(this.value);

  static BackupRunStatus fromValue(String v) => switch (v) {
    "in_progress" => BackupRunStatus.inProgress,
    "completed" => BackupRunStatus.completed,
    "failed" => BackupRunStatus.failed,
    _ => BackupRunStatus.inProgress,
  };
}

enum BackupErrorCode {
  authRequired("auth_required"),
  folderAccessLost("folder_access_lost"),
  wifiRequired("wifi_required"),
  icloudUnavailable("icloud_unavailable"),
  networkError("network_error"),
  storageFull("storage_full"),
  passkeyMissing("passkey_missing"),
  unknown("unknown");

  final String value;

  const BackupErrorCode(this.value);

  BackupDestinationErrorTypes get destinationErrorType => switch (this) {
    BackupErrorCode.authRequired => BackupDestinationErrorTypes.authRequired,
    BackupErrorCode.folderAccessLost || BackupErrorCode.icloudUnavailable =>
      BackupDestinationErrorTypes.destinationUnavailable,
    BackupErrorCode.wifiRequired => BackupDestinationErrorTypes.wifiRequired,
    BackupErrorCode.passkeyMissing => BackupDestinationErrorTypes.invalidInput,
    BackupErrorCode.networkError => BackupDestinationErrorTypes.networkError,
    BackupErrorCode.storageFull => BackupDestinationErrorTypes.storageFull,
    BackupErrorCode.unknown => BackupDestinationErrorTypes.operationFailure,
  };

  static BackupErrorCode? tryFromValue(String? v) {
    if (v == null || v.isEmpty) return null;
    return switch (v) {
      'auth_required' => BackupErrorCode.authRequired,
      'folder_access_lost' => BackupErrorCode.folderAccessLost,
      'wifi_required' => BackupErrorCode.wifiRequired,
      'icloud_unavailable' => BackupErrorCode.icloudUnavailable,
      'network_error' => BackupErrorCode.networkError,
      'storage_full' => BackupErrorCode.storageFull,
      'passkey_missing' => BackupErrorCode.passkeyMissing,
      _ => BackupErrorCode.unknown,
    };
  }
}

enum ExerciseType {
  strength("strength"),
  cardio("cardio");

  final String value;

  const ExerciseType(this.value);

  factory ExerciseType.fromValue(String v) => ExerciseType.values.firstWhere(
    (t) => t.value == v,
    orElse: () => ExerciseType.strength,
  );
}

enum ExerciseWeightProgress {
  positive("positive"),
  negative("negative");

  final String value;

  const ExerciseWeightProgress(this.value);

  factory ExerciseWeightProgress.fromValue(String v) =>
      ExerciseWeightProgress.values.firstWhere(
        (s) => s.value == v,
        orElse: () => ExerciseWeightProgress.positive,
      );
}

enum CardioUnitType {
  distance("distance"),
  action("action");

  final String value;

  const CardioUnitType(this.value);

  factory CardioUnitType.fromValue(String v) => CardioUnitType.values
      .firstWhere((t) => t.value == v, orElse: () => CardioUnitType.distance);
}

enum CardioBaseMode {
  time("time"),
  units("units");

  final String value;

  const CardioBaseMode(this.value);

  factory CardioBaseMode.fromValue(String v) => CardioBaseMode.values
      .firstWhere((t) => t.value == v, orElse: () => CardioBaseMode.time);
}

enum CardioSetType {
  constant("constant"),
  interval("interval");

  final String value;

  const CardioSetType(this.value);

  factory CardioSetType.fromValue(String v) => CardioSetType.values.firstWhere(
    (t) => t.value == v,
    orElse: () => CardioSetType.constant,
  );
}

enum EquipmentRarity {
  veryCommon("very_common"),
  common("common"),
  uncommon("uncommon"),
  rare("rare"),
  legendary("legendary");

  final String value;

  const EquipmentRarity(this.value);

  static EquipmentRarity fromValue(String v) => switch (v) {
    "very_common" => EquipmentRarity.veryCommon,
    "common" => EquipmentRarity.common,
    "uncommon" => EquipmentRarity.uncommon,
    "rare" => EquipmentRarity.rare,
    "legendary" => EquipmentRarity.legendary,
    _ => EquipmentRarity.veryCommon,
  };
}

enum MigrationStatus {
  pending("pending"),
  applied("applied"),
  rolledBack("rolled_back"),
  failed("failed");

  final String value;

  const MigrationStatus(this.value);

  static MigrationStatus fromValue(String v) => switch (v) {
    "pending" => MigrationStatus.pending,
    "applied" => MigrationStatus.applied,
    "rolled_back" => MigrationStatus.rolledBack,
    "failed" => MigrationStatus.failed,
    _ => MigrationStatus.pending,
  };
}

enum MigrationDirection {
  up("up"),
  down("down");

  final String value;

  const MigrationDirection(this.value);

  static MigrationDirection fromValue(String v) => switch (v) {
    "up" => MigrationDirection.up,
    "down" => MigrationDirection.down,
    _ => MigrationDirection.up,
  };
}
