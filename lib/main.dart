import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/finance_repository.dart';
import 'services/api_client.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiClient();
  final repository = FinanceRepository(api);
  final state = AppState(repository: repository);
  await state.init();
  runApp(ChangeNotifierProvider<AppState>.value(value: state, child: const KharjbanApp()));
}
