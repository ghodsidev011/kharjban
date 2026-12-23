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
  // اول صفحهٔ برنامه (اسپلش) نشان داده می‌شود و بعد داده‌ها از سرور بارگذاری می‌شوند؛
  // اینطور برنامه هنگام اتصال کند شبکه قفل و سفید نمی‌ماند.
  runApp(ChangeNotifierProvider<AppState>.value(value: state, child: const KharjbanApp()));
  await state.init();
}
