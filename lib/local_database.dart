export 'local_database_stub.dart' hide createLocalDatabase;
import 'local_database_stub.dart';

import 'local_database_stub.dart'
    if (dart.library.io) 'local_database_native.dart'
    if (dart.library.html) 'local_database_web.dart'
    as local_database_impl;

LocalDatabase createLocalDatabase() =>
    local_database_impl.createLocalDatabase();
