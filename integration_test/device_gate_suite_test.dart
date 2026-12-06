import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'accessibility/semantics_audit_test.dart' as semantics_audit;
import 'flows/critical_journey_test.dart' as critical_journey;
import 'flows/user_flows_test.dart' as user_flows;
import 'performance/perf_smoke_test.dart' as perf_smoke;
import 'rendering/render_validation_test.dart' as render_validation;
import 'rendering/shader_family_validation_test.dart'
    as shader_family_validation;

void main() {
  // Register integration-test result reporting for the whole suite.
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('user_flows_test.dart', user_flows.main);
  group('critical_journey_test.dart', critical_journey.main);
  group('render_validation_test.dart', render_validation.main);
  group('shader_family_validation_test.dart', shader_family_validation.main);
  group('perf_smoke_test.dart', perf_smoke.main);
  group('semantics_audit_test.dart', semantics_audit.main);
}
