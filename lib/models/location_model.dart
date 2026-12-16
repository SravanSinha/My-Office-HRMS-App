import '../core/network/api_service.dart';

/// A state, district or taluka. [id] is null when the employee typed a name
/// that is not in the location master.
class Place {
  const Place(this.name, {this.id, this.parentId});
  final int? id;
  final String name;

  /// District: its state id. Taluka: its district id.
  final int? parentId;

  bool get typed => id == null;

  @override
  bool operator ==(Object other) => other is Place && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// location_master/pincode/lookup/ answer.
class PincodeInfo extends JsonModel {
  const PincodeInfo(super.raw);

  bool get found => flag('found');
  String get pincode => text('pincode');
  Place? get state => _place('state', 'state_id');
  Place? get district => _place('district', 'district_id');
  List<Place> get talukas => arr('taluka_options')
      .map((e) => Json.map(e))
      .where((m) => Json.str(m['name']) != null)
      .map((m) => Place(Json.str(m['name'])!, id: Json.intOf(m['id']), parentId: Json.intOf(m['district_id'])))
      .toList();
  List<String> get localities => arr('localities').map((e) => Json.str(e)).whereType<String>().toList();

  /// Every area (post office) under this pincode, one row per locality name.
  List<PostOffice> get areas {
    final seen = <String>{};
    final out = <PostOffice>[];
    for (final e in arr('post_offices')) {
      final o = PostOffice(Json.map(e));
      if (o.label.isEmpty || !seen.add(o.label.toLowerCase())) continue;
      out.add(o);
    }
    for (final l in localities) {
      if (seen.add(l.toLowerCase())) out.add(PostOffice({'locality': l}));
    }
    return out;
  }

  /// "Kothrud, Pune · Maharashtra"
  String get summary {
    final first = localities.isNotEmpty ? localities.first : null;
    final parts = [if (first != null) first, if (district != null) district!.name].join(', ');
    return [if (parts.isNotEmpty) parts, if (state != null) state!.name].join(' · ');
  }

  Place? _place(String name, String id) {
    final n = str(name);
    return n == null ? null : Place(n, id: intOrNull(id));
  }
}

/// location_master/pincode/search/ row.
class PincodeHit extends JsonModel {
  const PincodeHit(super.raw);

  String get pincode => text('pincode');
  String get locality => text('locality');
  Place? get state => _p('state', 'state_id');
  Place? get district => _p('district', 'district_id', 'state_id');
  Place? get taluka => _p('taluka', 'taluka_id', 'district_id');

  /// "Haveli · Pune · Maharashtra"
  String get where => [taluka?.name, district?.name, state?.name].whereType<String>().join(' · ');

  Place? _p(String name, String id, [String? parent]) {
    final n = str(name);
    return n == null ? null : Place(n, id: intOrNull(id), parentId: parent == null ? null : intOrNull(parent));
  }
}

/// A post office / locality row of a pincode lookup.
class PostOffice extends JsonModel {
  const PostOffice(super.raw);

  String get label => str('locality') ?? str('name') ?? '';
  String? get typeLabel => str('office_type_label');
  Place? get taluka {
    final n = str('taluka');
    return n == null ? null : Place(n, id: intOrNull('taluka_id'), parentId: intOrNull('district_id'));
  }

  /// "Haveli · Sub office"
  String get detail => [taluka?.name, typeLabel].whereType<String>().join(' · ');
}
