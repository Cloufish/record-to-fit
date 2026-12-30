import 'scenes_abs.dart';
import 'scenes_barbell.dart';
import 'scenes_body.dart';
import 'scenes_cable.dart';
import 'scenes_drills.dart';
import 'scenes_dumbbell.dart';
import 'scenes_kettlebell.dart';
import 'scenes_machine.dart';
import 'scenes_partner.dart';
import 'scenes_sport.dart';
import 'scenes_stretch.dart';
import 'stage.dart';

/// Every exercise drawn here, by the name tool/drawings.txt calls it.
final pictures = <String, Picture>{
  ...barbellPictures,
  ...cablePictures,
  ...dumbbellPictures,
  ...kettlebellPictures,
  ...absPictures,
  ...bodyPictures,
  ...sportPictures,
  ...drillPictures,
  ...machinePictures,
  ...stretchPictures,
  ...partnerPictures,
};
