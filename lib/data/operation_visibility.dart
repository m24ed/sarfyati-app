bool isVisibleOperation(Map<String, dynamic> data) =>
    !(data['type'] == 'transfer' &&
        data['status'] == 'reversed' &&
        (data['transferVersion'] == 2 || data['legacyMovementId'] is String));
