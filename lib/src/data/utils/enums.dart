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

  static CreatedBy fromValue(String v) => CreatedBy.values.firstWhere(
    (c) => c.value == v,
    orElse: () => CreatedBy.user,
  );
}

enum EditorType {
  basic("basic"),
  advanced("advanced"),
  cardio("cardio");

  final String value;

  const EditorType(this.value);

  static EditorType fromValue(String v) => EditorType.values.firstWhere(
    (e) => e.value == v,
    orElse: () => EditorType.basic,
  );
}

enum MuscleGroup {
  full("full"),
  push("push"),
  pull("pull"),
  legs("legs"),
  core("core");

  final String value;

  const MuscleGroup(this.value);

  static MuscleGroup fromValue(String v) => MuscleGroup.values.firstWhere(
    (m) => m.value == v,
    orElse: () => MuscleGroup.full,
  );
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

  static final Map<String, Muscle> _byValue = {
    for (final v in values) v.value: v,
  };

  static Muscle fromValue(String v) => _byValue[v] ?? Muscle.chest;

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

  static Gender fromValue(String v) =>
      Gender.values.firstWhere((g) => g.value == v, orElse: () => Gender.other);
}

enum Units {
  metric("metric"),
  imperial("imperial");

  final String value;

  const Units(this.value);

  static Units fromValue(String v) =>
      Units.values.firstWhere((u) => u.value == v, orElse: () => Units.metric);
}

enum ThemeType {
  system("system"),
  light("light"),
  dark("dark");

  final String value;

  const ThemeType(this.value);

  static ThemeType fromValue(String v) => ThemeType.values.firstWhere(
    (t) => t.value == v,
    orElse: () => ThemeType.system,
  );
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

  static VideoPlatform fromValue(String v) => VideoPlatform.values.firstWhere(
    (p) => p.value == v,
    orElse: () => VideoPlatform.youtube,
  );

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

  static PictureStorage fromValue(String v) => PictureStorage.values.firstWhere(
    (p) => p.value == v,
    orElse: () => PictureStorage.files,
  );
}

enum Difficulty {
  beginner(1),
  beginnerIntermediate(2),
  intermediate(3),
  intermediateAdvanced(4),
  advanced(5);

  final int value;

  const Difficulty(this.value);

  static Difficulty fromValue(int v) => Difficulty.values.firstWhere(
    (d) => d.value == v,
    orElse: () => Difficulty.beginner,
  );
}

enum WorkoutTimeOfDay {
  anytime("anytime"),
  morning("morning"),
  afternoon("afternoon"),
  evening("evening"),
  night("night");

  final String value;

  const WorkoutTimeOfDay(this.value);

  static WorkoutTimeOfDay fromValue(String v) => WorkoutTimeOfDay.values
      .firstWhere((t) => t.value == v, orElse: () => WorkoutTimeOfDay.anytime);
}

enum SetUpStatus {
  notStarted("not_started"),
  skipped("skipped"),
  completed("completed");

  final String value;

  const SetUpStatus(this.value);

  static SetUpStatus fromValue(String v) => SetUpStatus.values.firstWhere(
    (s) => s.value == v,
    orElse: () => SetUpStatus.notStarted,
  );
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

  static ProgressStatus fromValue(String v) => ProgressStatus.values.firstWhere(
    (p) => p.value == v,
    orElse: () => ProgressStatus.inProgress,
  );
}

enum WeightGoalPhase {
  bulk("bulk"),
  cut("cut"),
  maintain("maintain");

  final String value;

  const WeightGoalPhase(this.value);

  static WeightGoalPhase fromValue(String v) => WeightGoalPhase.values
      .firstWhere((g) => g.value == v, orElse: () => WeightGoalPhase.bulk);
}

enum WorkoutPhase {
  endurance("endurance"),
  hypertrophy("hypertrophy"),
  maxStrength("max_strength"),
  power("power");

  final String value;

  const WorkoutPhase(this.value);

  static WorkoutPhase fromValue(String v) => WorkoutPhase.values.firstWhere(
    (p) => p.value == v,
    orElse: () => WorkoutPhase.endurance,
  );
}

enum WorkoutSetExerciseDifficultyType {
  rir("RIR"),
  rpe("RPE"),
  rmp("RMP");

  final String value;

  const WorkoutSetExerciseDifficultyType(this.value);

  static WorkoutSetExerciseDifficultyType fromValue(String v) =>
      WorkoutSetExerciseDifficultyType.values.firstWhere(
        (d) => d.value == v,
        orElse: () => WorkoutSetExerciseDifficultyType.rir,
      );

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

  static WorkoutSetType fromValue(String v) => WorkoutSetType.values.firstWhere(
    (t) => t.value == v,
    orElse: () => WorkoutSetType.standard,
  );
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

  static WorkoutPlanWeekScheduleMode fromValue(String v) =>
      WorkoutPlanWeekScheduleMode.values.firstWhere(
        (s) => s.value == v,
        orElse: () => WorkoutPlanWeekScheduleMode.automatic,
      );
}

enum ReminderSchedule {
  daily("daily"),
  weekly("weekly"),
  monthly("monthly");

  final String value;

  const ReminderSchedule(this.value);

  static ReminderSchedule fromValue(String v) => ReminderSchedule.values
      .firstWhere((s) => s.value == v, orElse: () => ReminderSchedule.daily);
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

  static final Map<String, FoodCategory> _byValue = {
    for (final v in values) v.value: v,
  };

  static FoodCategory fromValue(String v) => _byValue[v] ?? FoodCategory.other;
}

enum MealType {
  breakfast("breakfast"),
  lunch("lunch"),
  dinner("dinner"),
  snack("snack");

  final String value;

  const MealType(this.value);

  static MealType fromValue(String v) => MealType.values.firstWhere(
    (m) => m.value == v,
    orElse: () => MealType.snack,
  );
}

enum MacroGoalType {
  flat("flat"),
  calorieCycling("calorie_cycling");

  final String value;

  const MacroGoalType(this.value);

  static MacroGoalType fromValue(String v) => MacroGoalType.values.firstWhere(
    (w) => w.value == v,
    orElse: () => MacroGoalType.flat,
  );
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

  String get defaultDestinationLabel => switch (this) {
    BackupProvider.googleDrive => 'My Fitness Tale Backups',
    BackupProvider.iCloud => 'iCloud Drive • My Fitness Tale',
    _ => '',
  };

  static BackupProvider defaultForIos(bool isIos) =>
      isIos ? BackupProvider.iCloud : BackupProvider.googleDrive;

  static List<BackupProvider> supportedValuesForIos(bool isIos) => isIos
      ? const [BackupProvider.iCloud, BackupProvider.localFile]
      : const [BackupProvider.googleDrive, BackupProvider.localFile];

  static BackupProvider fromValue(String v) => BackupProvider.values.firstWhere(
    (p) => p.value == v,
    orElse: () => BackupProvider.googleDrive,
  );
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

  static BackupSchedule fromValue(String v) => BackupSchedule.values.firstWhere(
    (s) => s.value == v,
    orElse: () => BackupSchedule.daily,
  );
}

enum BackupRunStatus {
  inProgress("in_progress"),
  completed("completed"),
  failed("failed");

  final String value;

  const BackupRunStatus(this.value);

  static BackupRunStatus fromValue(String v) =>
      BackupRunStatus.values.firstWhere(
        (s) => s.value == v,
        orElse: () => BackupRunStatus.inProgress,
      );
}

enum BackupErrorCode implements ErrorTypes {
  authRequired("auth_required", "Authentication Required"),
  folderAccessLost("folder_access_lost", "Destination Unavailable"),
  wifiRequired("wifi_required", "Wi-Fi Required"),
  icloudUnavailable("icloud_unavailable", "Destination Unavailable"),
  networkError("network_error", "Network Error"),
  storageFull("storage_full", "Storage Full"),
  passkeyMissing("passkey_missing", "Invalid Input"),
  invalidInput("invalid_input", "Invalid Input"),
  unknown("unknown", "Operation Failure");

  final String value;

  @override
  final String name;

  const BackupErrorCode(this.value, this.name);

  static final Map<String, BackupErrorCode> _byValue = {
    for (final v in values) v.value: v,
  };

  static BackupErrorCode? tryFromValue(String? v) {
    if (v == null || v.isEmpty) return null;
    return _byValue[v] ?? BackupErrorCode.unknown;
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

  static EquipmentRarity fromValue(String v) =>
      EquipmentRarity.values.firstWhere(
        (r) => r.value == v,
        orElse: () => EquipmentRarity.veryCommon,
      );
}

enum MigrationStatus {
  pending("pending"),
  applied("applied"),
  rolledBack("rolled_back"),
  failed("failed");

  final String value;

  const MigrationStatus(this.value);

  static MigrationStatus fromValue(String v) => MigrationStatus.values
      .firstWhere((s) => s.value == v, orElse: () => MigrationStatus.pending);
}

enum MigrationDirection {
  up("up"),
  down("down");

  final String value;

  const MigrationDirection(this.value);

  static MigrationDirection fromValue(String v) => MigrationDirection.values
      .firstWhere((d) => d.value == v, orElse: () => MigrationDirection.up);
}

enum SeedPack {
  fitnessLibrary("fitness_library"),
  workoutsAndPlans("workouts_and_plans"),
  foods("foods"),
  recipes("recipes");

  final String value;

  const SeedPack(this.value);

  Set<SeedPack> get dependencies => switch (this) {
    SeedPack.fitnessLibrary => const {},
    SeedPack.workoutsAndPlans => const {SeedPack.fitnessLibrary},
    SeedPack.foods => const {},
    SeedPack.recipes => const {SeedPack.foods},
  };

  Set<SeedPack> get dependents => switch (this) {
    SeedPack.fitnessLibrary => const {SeedPack.workoutsAndPlans},
    SeedPack.workoutsAndPlans => const {},
    SeedPack.foods => const {SeedPack.recipes},
    SeedPack.recipes => const {},
  };

  String get displayTitle => switch (this) {
    SeedPack.fitnessLibrary => 'Fitness Library',
    SeedPack.workoutsAndPlans => 'Workouts & Plans',
    SeedPack.foods => 'Foods',
    SeedPack.recipes => 'Meals & Recipes',
  };

  String get displayDescription => switch (this) {
    SeedPack.fitnessLibrary => 'Equipments & exercises',
    SeedPack.workoutsAndPlans => 'Workout & workout plans',
    SeedPack.foods => 'Whole offline foods',
    SeedPack.recipes => 'Offline meals',
  };

  static const Set<SeedPack> all = {
    SeedPack.fitnessLibrary,
    SeedPack.workoutsAndPlans,
    SeedPack.foods,
    SeedPack.recipes,
  };

  static const List<SeedPack> installOrder = [
    SeedPack.fitnessLibrary,
    SeedPack.workoutsAndPlans,
    SeedPack.foods,
    SeedPack.recipes,
  ];

  static Set<SeedPack> expandDependencies(Set<SeedPack> packs) {
    final expanded = <SeedPack>{...packs};
    final queue = <SeedPack>[...packs];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      for (final dep in current.dependencies) {
        if (expanded.add(dep)) {
          queue.add(dep);
        }
      }
    }
    return expanded;
  }

  static final Map<String, SeedPack> _byValue = {
    for (final v in values) v.value: v,
  };

  static SeedPack fromValue(String v) =>
      _byValue[v] ?? (throw ArgumentError.value(v, 'v', 'Unknown SeedPack'));
}

enum SeedSource {
  localJson("local_json");

  final String value;

  const SeedSource(this.value);

  static final Map<String, SeedSource> _byValue = {
    for (final v in values) v.value: v,
  };

  static SeedSource fromValue(String v) =>
      _byValue[v] ?? (throw ArgumentError.value(v, 'v', 'Unknown SeedSource'));
}
