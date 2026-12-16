import 'package:flutter/material.dart';

/// Tracker icons by name. A constant map of `Icons.*` so icon tree shaking
/// keeps working. Stored on a tracker as the key. Material has no `stacks` or
/// `function`; the nav draws stacks (NavGlyphs) and the formula UI uses text.
const Map<String, IconData> kTrackerIcons = <String, IconData>{
  'monitor_weight': Icons.monitor_weight_rounded,
  'content_cut': Icons.content_cut_rounded,
  'favorite': Icons.favorite_rounded,
  'smoking_rooms': Icons.smoking_rooms_rounded,
  'water_drop': Icons.water_drop_rounded,
  'bedtime': Icons.bedtime_rounded,
  'mood': Icons.mood_rounded,
  'medication': Icons.medication_rounded,
  'directions_car': Icons.directions_car_rounded,
  'badge': Icons.badge_rounded,
  'menu_book': Icons.menu_book_rounded,
  'flight_takeoff': Icons.flight_takeoff_rounded,
  'no_drinks': Icons.no_drinks_rounded,
  'local_cafe': Icons.local_cafe_rounded,
  'directions_run': Icons.directions_run_rounded,
  'sports_tennis': Icons.sports_tennis_rounded,
  'health_and_safety': Icons.health_and_safety_rounded,
  'science': Icons.science_rounded,
  'credit_card': Icons.credit_card_rounded,
  'celebration': Icons.celebration_rounded,
  'star': Icons.star_rounded,
  'fitness_center': Icons.fitness_center_rounded,
  'self_improvement': Icons.self_improvement_rounded,
  'restaurant': Icons.restaurant_rounded,
  'lunch_dining': Icons.lunch_dining_rounded,
  'coffee': Icons.coffee_rounded,
  'local_bar': Icons.local_bar_rounded,
  'cake': Icons.cake_rounded,
  'pets': Icons.pets_rounded,
  'child_care': Icons.child_care_rounded,
  'home': Icons.home_rounded,
  'work': Icons.work_rounded,
  'school': Icons.school_rounded,
  'savings': Icons.savings_rounded,
  'payments': Icons.payments_rounded,
  'receipt_long': Icons.receipt_long_rounded,
  'shopping_cart': Icons.shopping_cart_rounded,
  'shopping_bag': Icons.shopping_bag_rounded,
  'build': Icons.build_rounded,
  'handyman': Icons.handyman_rounded,
  'bolt': Icons.bolt_rounded,
  'local_gas_station': Icons.local_gas_station_rounded,
  'electric_car': Icons.electric_car_rounded,
  'pedal_bike': Icons.pedal_bike_rounded,
  'hiking': Icons.hiking_rounded,
  'sports_soccer': Icons.sports_soccer_rounded,
  'sports_basketball': Icons.sports_basketball_rounded,
  'sports_esports': Icons.sports_esports_rounded,
  'music_note': Icons.music_note_rounded,
  'headphones': Icons.headphones_rounded,
  'movie': Icons.movie_rounded,
  'camera_alt': Icons.camera_alt_rounded,
  'photo_camera': Icons.photo_camera_rounded,
  'brush': Icons.brush_rounded,
  'palette': Icons.palette_rounded,
  'code': Icons.code_rounded,
  'laptop': Icons.laptop_rounded,
  'phone_android': Icons.phone_android_rounded,
  'watch': Icons.watch_rounded,
  'event': Icons.event_rounded,
  'calendar_month': Icons.calendar_month_rounded,
  'alarm': Icons.alarm_rounded,
  'timer': Icons.timer_rounded,
  'schedule': Icons.schedule_rounded,
  'hourglass_empty': Icons.hourglass_empty_rounded,
  'luggage': Icons.luggage_rounded,
  'beach_access': Icons.beach_access_rounded,
  'nightlight': Icons.nightlight_rounded,
  'spa': Icons.spa_rounded,
  'vaccines': Icons.vaccines_rounded,
  'monitor_heart': Icons.monitor_heart_rounded,
  'bloodtype': Icons.bloodtype_rounded,
  'thermostat': Icons.thermostat_rounded,
  'scale': Icons.scale_rounded,
  'straighten': Icons.straighten_rounded,
  'height': Icons.height_rounded,
  'wc': Icons.wc_rounded,
  'yard': Icons.yard_rounded,
  'park': Icons.park_rounded,
  'eco': Icons.eco_rounded,
  'recycling': Icons.recycling_rounded,
  'cleaning_services': Icons.cleaning_services_rounded,
  'local_laundry_service': Icons.local_laundry_service_rounded,
  'local_florist': Icons.local_florist_rounded,
  'key': Icons.key_rounded,
  'lock': Icons.lock_rounded,
  'verified_user': Icons.verified_user_rounded,
  'description': Icons.description_rounded,
  'shield': Icons.shield_rounded,
  'trending_up': Icons.trending_up_rounded,
  'bar_chart': Icons.bar_chart_rounded,
  'insights': Icons.insights_rounded,
  'tag': Icons.tag_rounded,
  'flag': Icons.flag_rounded,
  'bookmark': Icons.bookmark_rounded,
  'emoji_events': Icons.emoji_events_rounded,
  'volunteer_activism': Icons.volunteer_activism_rounded,
  'diversity_1': Icons.diversity_1_rounded,
  'family_restroom': Icons.family_restroom_rounded,
  'smoke_free': Icons.smoke_free_rounded,
  'local_pharmacy': Icons.local_pharmacy_rounded,
  'person_off': Icons.person_off_rounded,
  'wine_bar': Icons.wine_bar_rounded,
  'sports_gymnastics': Icons.sports_gymnastics_rounded,
};

const String kDefaultTrackerIcon = 'tag';

/// The icon for [name]. Unknown names fall back to a tag.
IconData iconFor(String name) => kTrackerIcons[name] ?? Icons.tag_rounded;

/// Label for search and semantics: `water_drop` is "water drop".
String iconLabel(String name) => name.replaceAll('_', ' ');

/// Names matching [query] (all words must appear in the label). Empty query
/// returns every name.
List<String> searchTrackerIcons(String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return kTrackerIcons.keys.toList(growable: false);
  return kTrackerIcons.keys
      .where((n) {
        final l = iconLabel(n);
        return words.every(l.contains);
      })
      .toList(growable: false);
}
