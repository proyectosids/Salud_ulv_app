import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/anthro_records_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/cycling/cycling_records_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/running/running_records_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/walk/walk_records_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/containers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/listviews.dart';

class MainProgressPage extends StatelessWidget {
  const MainProgressPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: CustomTextWidget(label: "Progreso", fontSize: context.fontsSize.headline, fontWeight: .w700,),
        backgroundColor: context.colors.surface,
      ),
    
      backgroundColor: Colors.transparent,
      // backgroundColor: context.colors.low,
      body: Padding(
        padding: EdgeInsets.all(context.spacing.md),
        child: CustomListView(
          lines: 1,
          orientation: .vertical,
          spacing: context.spacing.md,
    
          
    
          widgets: [
            GridActionTile(
              // icon: FontAwesomeIcons.personWalking,
              image: Image.asset('assets/images/persons/walk_foot.webp',),
              labelPrefix: 'Caminatas',
              label: 'Pasos y distancia',
              // gradientColors: [context.colors.low.withAlpha(60), context.colors.primary,],
              // useGradient: true,
              showOverlay: true,
              
              // imageHeight: 150,
              // showOverlay: false,
              labelFontSize: context.fontsSize.headline,
              // glass: true,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => WalkRecordsPage()),
                );
              },
            ),
            GridActionTile(
              // image: Image.asset('assets/images/jogging.png'),
              image: Image.asset('assets/images/persons/running_foot.webp',),
              labelPrefix: 'Running',
              label: 'Velocidad y ritmo',
              // imageDarkness: 0.1,
              // prefixAtTop: ,
              // imageAsBackground: fals,
              
              // gradientColors: [context.colors.low.withAlpha(60), Colors.amber.withAlpha(150),],
              // // showImageFade: false,
              // useGradient: true,
              showOverlay: true,
              // isSquare: false,
              // imageHeight: 150,
              labelFontSize: context.fontsSize.headline,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => RunningRecordsPage()),
              ),
            ),
    
            GridActionTile(
              image: Image.asset('assets/images/persons/cycling_person.webp',),
              labelPrefix: 'Ciclismo',
              label: 'Velocidad, altura y distancia',
              // widthOption: .threeQuarters,
              // gradientColors: [context.colors.low.withAlpha(60), Colors.orange,],
              // useGradient: true,
              // isSquare: false,
    
              // imageHeight: 150,
              showOverlay: true,
              labelFontSize: context.fontsSize.headline,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => CyclingRecordsPage()),
              ),
            ),
    
            GridActionTile(
              image: Image.asset('assets/images/persons/anthro_person.webp',),
              labelPrefix: 'Antropometría',
              label: 'Medidas corporales y su progreso',
              // icon: FontAwesomeIcons.personRunning,
              // gradientColors: [Colors.orange.withAlpha(50), Colors.orange.withAlpha(200),],
              // useGradient: true,
              showOverlay: true,
              // imageHeight: 150,
              labelFontSize: context.fontsSize.headline,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AnthroRecordsPage(),
                  ),
                );
              },
            ),
            // GridActionTile(
            //   icon: Icons.restaurant,
            //   label: 'Nutrición',
            //   onTap: () {},
            // ),
            // GridActionTile(
            //   icon: Icons.person,
            //   label: 'Perfil',
            //   onTap: () {},
            // ),
          ],
        ),
      ),
    );
  }
}
