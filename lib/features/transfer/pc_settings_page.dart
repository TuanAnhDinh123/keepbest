import 'package:keepbest/core/transfer/pc_share.dart';
import 'package:keepbest/data/pc_transfer.dart';
import 'package:keepbest/features/transfer/pc_services.dart';
import 'package:keepbest/ui/app_colors.dart';
import 'package:keepbest/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Nhập thông tin thư mục share trên PC. Chỉ lưu khi đã thử kết nối và ghi được,
/// rồi trả về [PcShare] đó.
class PcSettingsPage extends StatefulWidget {
  const PcSettingsPage({super.key, required this.services});

  final PcServices services;

  @override
  State<PcSettingsPage> createState() => _PcSettingsPageState();
}

class _PcSettingsPageState extends State<PcSettingsPage> {
  final _form = GlobalKey<FormState>();
  final _host = TextEditingController();
  final _share = TextEditingController();
  final _folder = TextEditingController();
  final _user = TextEditingController();
  final _password = TextEditingController();
  bool _checking = false;
  bool _showPassword = false;
  TransferError? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final saved = await widget.services.store.load();
    if (saved == null || !mounted) return;
    // Không đè lên chữ người dùng đã kịp gõ.
    final fields = [_host, _share, _folder, _user, _password];
    if (fields.any((field) => field.text.isNotEmpty)) return;
    _host.text = saved.host;
    _share.text = saved.share;
    _folder.text = saved.folder;
    _user.text = saved.user;
    _password.text = saved.password;
  }

  @override
  void dispose() {
    for (final controller in [_host, _share, _folder, _user, _password]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _checkAndSave() async {
    // Dán cả `\\192.168.1.10\Clip\android` vào ô địa chỉ cũng được.
    final address = parseShareAddress(_host.text);
    _host.text = address.host;
    if (address.share case final name?) {
      _share.text = name;
      _folder.text = address.folder;
    }
    if (!_form.currentState!.validate()) return;

    final share = PcShare(
      host: address.host,
      share: _share.text.trim(),
      user: _user.text.trim(),
      password: _password.text,
      folder: splitPath(_folder.text).join('/'),
    );
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      await widget.services.transfer.check(share);
    } catch (error) {
      debugPrint('Không kết nối được PC: $error');
      if (!mounted) return;
      return setState(() {
        _checking = false;
        _error = error is TransferException ? error.error : TransferError.other;
      });
    }
    var message = Strings.pcConnected;
    try {
      await widget.services.store.save(share);
    } catch (error) {
      debugPrint('Không lưu được thông tin PC: $error');
      message = Strings.pcSaveFailed;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    Navigator.of(context).pop(share);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(Strings.pcSettingsTitle)),
    body: SafeArea(
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(Strings.pcSettingsHint),
            const SizedBox(height: 16),
            _buildField(_host, Strings.pcHost, hint: Strings.pcHostHint),
            _buildField(_share, Strings.pcShare, hint: Strings.pcShareHint),
            _buildField(
              _folder,
              Strings.pcFolder,
              hint: Strings.pcFolderHint,
              required: false,
            ),
            _buildField(_user, Strings.pcUser),
            _buildField(
              _password,
              Strings.pcPassword,
              obscure: !_showPassword,
              suffix: IconButton(
                tooltip: _showPassword
                    ? Strings.hidePassword
                    : Strings.showPassword,
                onPressed: () => setState(() => _showPassword = !_showPassword),
                icon: Icon(
                  _showPassword ? Icons.visibility_off : Icons.visibility,
                ),
              ),
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  transferErrorText(error),
                  style: const TextStyle(color: AppColors.delete),
                ),
              ),
            FilledButton(
              onPressed: _checking ? null : _checkAndSave,
              child: _checking
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(Strings.pcCheckAndSave),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildField(
    TextEditingController controller,
    String label, {
    String? hint,
    bool obscure = false,
    bool required = true,
    Widget? suffix,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      obscureText: obscure,
      autocorrect: false,
      enableSuggestions: false,
      enabled: !_checking,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: suffix,
        border: const OutlineInputBorder(),
      ),
      validator: (value) => required && (value ?? '').trim().isEmpty
          ? Strings.fieldRequired
          : null,
    ),
  );
}
