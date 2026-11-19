import '../game/place_store.dart';
import 'wizard_lab_screen.dart' show LabArgs;
import 'wizard_road_screen.dart' show WizardRoadArgs;
import 'yaga_road_screen.dart' show YagaRoadArgs;

/// The route arguments of a saved [Place]. Roads open past their walk (the
/// player already saw it); the lab and the hut read their own saved state.
Object? placeArguments(Place place) {
  switch (place.route) {
    case '/yaga':
      return const YagaRoadArgs(startAtRopes: true);
    case '/wizard':
      return const WizardRoadArgs(startAtStarSpace: true);
    case '/wizard-lab':
      return LabArgs(skipGreeting: place.args['skipGreeting'] == true);
  }
  return null;
}
