import 'package:flutter/material.dart';

IconData savingsIcon(String purpose) => switch (purpose) {
      'travel' => Icons.flight_takeoff_rounded,
      'occasion' => Icons.celebration_rounded,
      'project' => Icons.business_center_rounded,
      'purchase' => Icons.shopping_bag_rounded,
      'emergency' => Icons.health_and_safety_rounded,
      _ => Icons.savings_rounded
    };
