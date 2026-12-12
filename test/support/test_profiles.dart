import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/profiles/profile_repository.dart';

/// A test profile of a girl.
const ChildProfile noa = ChildProfile(
  id: 'p_noa',
  name: 'נועה',
  gender: Gender.female,
);

/// A test profile of a boy.
const ChildProfile dan = ChildProfile(
  id: 'p_dan',
  name: 'דן',
  gender: Gender.male,
  grade: 3,
);

/// A profile repository in memory with [profiles]. The default is [noa].
MemoryProfileRepository profilesOf([
  List<ChildProfile> profiles = const [noa],
  String? activeId,
]) => MemoryProfileRepository.of(profiles, activeId: activeId);
