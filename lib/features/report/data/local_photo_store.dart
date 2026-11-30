import 'local_photo_store_interface.dart';
import 'local_photo_store_web.dart'
    if (dart.library.io) 'local_photo_store_io.dart'
    as impl;

export 'local_photo_store_interface.dart';

LocalPhotoStore createLocalPhotoStore() => impl.createLocalPhotoStore();
