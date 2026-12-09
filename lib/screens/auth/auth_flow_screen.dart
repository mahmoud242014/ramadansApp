import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../app.dart';
import '../../data/api_client.dart';
import '../../data/visitor_api.dart';
import '../../theme/brand.dart';
import 'countries.dart';
import 'pin_boxes.dart';

/// The site's visitor modal, as an app screen: phone, then either the six-digit
/// PIN for an existing account or the registration step for a new number.
///
/// The wording, the order of the steps and the palette are the site's own, so a
/// visitor who has used ramadans.site recognises every screen.
enum _Step { phone, pin, register, registerOtp, forgot, forgotOtp }

class AuthFlowScreen extends StatefulWidget {
  const AuthFlowScreen({super.key});

  @override
  State<AuthFlowScreen> createState() => _AuthFlowScreenState();
}

class _AuthFlowScreenState extends State<AuthFlowScreen> {
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _pin = TextEditingController();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _instagram = TextEditingController();
  final TextEditingController _whatsapp = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _newPin = TextEditingController();

  _Step _step = _Step.phone;
  Country _country = kDefaultCountry;
  String _gender = 'male';
  List<int>? _avatar;
  String? _avatarName;
  bool _busy = false;
  String _error = '';
  String _notice = '';
  String? _backdrop;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadBackdrop());
  }

  /// A real poster from the site behind the card, so the screen looks like the
  /// service rather than a form on a plain background. Falls back to the
  /// gradient when the site cannot be reached.
  Future<void> _loadBackdrop() async {
    try {
      final home = await AppScope.of(context).api.fetchHome();
      final poster = home.spotlight.isNotEmpty
          ? home.spotlight.first.poster
          : (home.series.isNotEmpty ? home.series.first.poster : '');
      if (!mounted || poster.isEmpty) return;
      setState(() => _backdrop = poster);
    } on ApiException {
      // The gradient is the fallback; nothing to say.
    }
  }

  @override
  void dispose() {
    for (final controller in <TextEditingController>[
      _phone,
      _pin,
      _name,
      _instagram,
      _whatsapp,
      _code,
      _newPin,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  VisitorApi get _visitor => AppScope.of(context).visitor;

  String get _fullPhone => '${_country.dial}${normalizeNational(_phone.text, _country)}';

  void _go(_Step step, {String error = '', String notice = ''}) {
    setState(() {
      _step = step;
      _error = error;
      _notice = notice;
      _busy = false;
    });
  }

  Future<void> _guard(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await work();
    } on VisitorException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'خطأ في الاتصال بالخادم');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitPhone() async {
    final national = normalizeNational(_phone.text, _country);
    final invalid = validateNational(national, _country);
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    _phone.text = national;
    await _guard(() async {
      final exists = await _visitor.phoneExists(
        countryCode: _country.dial,
        phone: national,
      );
      if (!mounted) return;
      _go(exists ? _Step.pin : _Step.register);
    });
  }

  Future<void> _signInWith(String pin) async {
    final result = await AppScope.of(context).auth.login(phone: _fullPhone, pin: pin);
    if (!mounted) return;
    if (result.isSuccess) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _error = result.error ?? 'PIN غير صحيح');
  }

  Future<void> _submitPin() async {
    final pin = _pin.text.trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(pin)) {
      setState(() => _error = '❌ يجب أن يكون الكود بالضبط 6 أرقام');
      return;
    }
    await _guard(() => _signInWith(pin));
  }

  Future<void> _pickAvatar() async {
    final messenger = ScaffoldMessenger.of(context);
    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 90,
      );
    } on PlatformException catch (error) {
      final denied = error.code == 'photo_access_denied' || error.code == 'camera_access_denied';
      messenger.showSnackBar(SnackBar(
        content: Text(denied
            ? 'لم نتمكن من الوصول إلى صورك، اسمح بالوصول من إعدادات الهاتف'
            : error.message ?? error.code),
      ));
      return;
    }
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _avatar = bytes;
      _avatarName = picked!.name.isEmpty ? 'avatar.jpg' : picked.name;
      _error = '';
    });
  }

  Future<void> _submitRegister() async {
    final name = _name.text.trim();
    final instagram = _instagram.text.trim();
    final pin = _pin.text;
    if (name.isEmpty) {
      setState(() => _error = '❌ الاسم مطلوب للمتابعة');
      return;
    }
    if (!RegExp(r'^[0-9]{6}$').hasMatch(pin)) {
      setState(() => _error = '❌ يجب أن يكون الكود من 6 أرقام بالضبط');
      return;
    }
    if (_avatar == null) {
      setState(() => _error = '❌ الصورة مطلوبة لإنشاء الحساب');
      return;
    }
    if (instagram.isEmpty) {
      setState(() => _error = '❌ انستجرام إجباري للمتابعة');
      return;
    }
    final whatsappRaw = _whatsapp.text.trim();
    String? whatsapp;
    if (whatsappRaw.isNotEmpty) {
      final clean = normalizeNational(whatsappRaw, _country);
      final invalid = validateNational(clean, _country);
      if (invalid != null) {
        setState(() => _error = '❌ رقم واتساب غير صحيح: $invalid');
        return;
      }
      whatsapp = clean;
    }
    await _guard(() async {
      final outcome = await _visitor.register(
        countryCode: _country.dial,
        phone: normalizeNational(_phone.text, _country),
        name: name,
        pin: pin,
        gender: _gender,
        instagram: instagram,
        whatsapp: whatsapp,
        avatarBytes: _avatar,
        avatarName: _avatarName,
      );
      if (!mounted) return;
      if (outcome.otpRequired) {
        _go(_Step.registerOtp, notice: 'أرسلنا كود تأكيد إلى رقمك، أدخله لإكمال إنشاء الحساب');
        return;
      }
      final token = outcome.token;
      if (token != null && token.isNotEmpty) {
        await AppScope.of(context).auth.adoptSession(token, _fullPhone, name: name);
        if (mounted) Navigator.of(context).pop(true);
        return;
      }
      await _signInWith(pin);
    });
  }

  Future<void> _submitRegisterOtp() async {
    if (_code.text.length != 6) {
      setState(() => _error = '❌ أدخل الكود المكوّن من 6 أرقام');
      return;
    }
    await _guard(() async {
      final token = await _visitor.verifyRegistrationOtp(
        countryCode: _country.dial,
        phone: normalizeNational(_phone.text, _country),
        code: _code.text,
      );
      if (!mounted) return;
      if (token != null && token.isNotEmpty) {
        await AppScope.of(context).auth.adoptSession(token, _fullPhone, name: _name.text.trim());
        if (mounted) Navigator.of(context).pop(true);
        return;
      }
      await _signInWith(_pin.text);
    });
  }

  Future<void> _requestReset() async {
    await _guard(() async {
      final expires = await _visitor.requestPinResetOtp(
        countryCode: _country.dial,
        phone: normalizeNational(_phone.text, _country),
      );
      if (!mounted) return;
      final minutes = expires == null ? null : (expires / 60).ceil();
      _go(
        _Step.forgotOtp,
        notice: minutes == null
            ? 'أرسلنا كود تأكيد إلى رقمك'
            : 'أرسلنا كود تأكيد إلى رقمك، صالح لمدة $minutes دقائق',
      );
    });
  }

  Future<void> _submitReset() async {
    if (_code.text.length < 4) {
      setState(() => _error = '❌ أدخل كود التأكيد المرسل إلى رقمك');
      return;
    }
    if (!RegExp(r'^[0-9]{6}$').hasMatch(_newPin.text)) {
      setState(() => _error = '❌ يجب أن يكون الكود الجديد 6 أرقام');
      return;
    }
    await _guard(() async {
      await _visitor.resetPin(
        countryCode: _country.dial,
        phone: normalizeNational(_phone.text, _country),
        code: _code.text,
        newPin: _newPin.text,
      );
      if (!mounted) return;
      await _signInWith(_newPin.text);
    });
  }

  Future<void> _pickCountry() async {
    final picked = await showModalBottomSheet<Country>(
      context: context,
      backgroundColor: Brand.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _CountrySheet(selected: _country),
    );
    if (picked != null && mounted) setState(() => _country = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.black,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.85),
            radius: 1.1,
            colors: <Color>[Color(0x668B0000), Brand.black],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (_backdrop != null)
              Image.network(
                _backdrop!,
                fit: BoxFit.cover,
                color: Colors.black.withValues(alpha: 0.62),
                colorBlendMode: BlendMode.darken,
                errorBuilder: (context, error, stack) => const SizedBox.shrink(),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Color(0xB3050505), Color(0xF2050505)],
                ),
              ),
            ),
            Positioned(
              right: -90,
              top: -60,
              child: Icon(
                Icons.nightlight_round,
                size: 380,
                color: Brand.gold.withValues(alpha: 0.045),
              ),
            ),
            _content(),
          ],
        ),
      ),
    );
  }

  Widget _content() {
    return SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: 6,
                left: 6,
                child: IconButton(
                  tooltip: 'إغلاق',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: _card(),
                  ),
                ),
              ),
            ],
          ),
        );
  }

  Widget _card() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
      decoration: BoxDecoration(
        color: Brand.card.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x33FFD700)),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 18)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const _Wordmark(),
          const SizedBox(height: 18),
          Text(
            'مرحباً بك في Ramadans.site',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: Brand.fontFamily,
              fontWeight: FontWeight.w900,
              fontSize: 22,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'لتجربة أفضل، يرجى تسجيل الدخول باستخدام رقم هاتفك. التسجيل يتم لمرة واحدة فقط للتعرف عليك عند عودتك.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: Brand.fontFamily,
              fontSize: 13,
              height: 1.6,
              color: Brand.textDim,
            ),
          ),
          const SizedBox(height: 18),
          if (_error.isNotEmpty) _alert(_error, error: true),
          if (_notice.isNotEmpty) _alert(_notice),
          ..._stepBody(),
        ],
      ),
    );
  }

  Widget _alert(String message, {bool error = false}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: error ? const Color(0x338B0000) : const Color(0x1AFFD700),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: error ? Brand.maroon : const Color(0x59FFD700)),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: Brand.fontFamily,
          fontSize: 13,
          height: 1.5,
          color: error ? const Color(0xFFFFD9D9) : Brand.gold,
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: Brand.fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      );

  Widget _hint(String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: Brand.fontFamily,
            fontSize: 11.5,
            height: 1.5,
            color: Brand.textDim,
          ),
        ),
      );

  Widget _submit(String label, VoidCallback onPressed) => FilledButton(
        onPressed: _busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Brand.maroon,
          minimumSize: const Size.fromHeight(52),
        ),
        child: _busy
            ? const SizedBox(
                width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      );

  List<Widget> _stepBody() {
    switch (_step) {
      case _Step.phone:
        return <Widget>[
          _label('رقم الموبايل'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              InkWell(
                onTap: _pickCountry,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Brand.field,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Brand.line),
                  ),
                  child: Row(
                    children: <Widget>[
                      Text(
                        _country.badge,
                        style: const TextStyle(
                          fontFamily: Brand.fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: Brand.gold,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _country.dial,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontFamily: Brand.fontFamily, fontWeight: FontWeight.w700),
                      ),
                      const Icon(Icons.arrow_drop_down_rounded, color: Brand.textDim),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(hintText: '501234567'),
                  onSubmitted: (_) => _submitPhone(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _submit('متابعة', _submitPhone),
        ];
      case _Step.pin:
        return <Widget>[
          _accountHeader(),
          const SizedBox(height: 16),
          _label('أدخل الكود التعريفي (PIN)'),
          PinBoxes(
            controller: _pin,
            autofocus: true,
            enabled: !_busy,
            onCompleted: (_) => _submitPin(),
          ),
          const SizedBox(height: 18),
          _submit('دخول', _submitPin),
          const SizedBox(height: 6),
          TextButton(
            onPressed: _busy ? null : _requestReset,
            child: const Text(
              'نسيت كلمة السر؟ (إرسال كود تأكيد على الموبايل)',
              style: TextStyle(fontSize: 12.5),
            ),
          ),
          TextButton(
            onPressed: _busy ? null : () => _go(_Step.phone),
            child: const Text('رجوع', style: TextStyle(color: Brand.textDim, fontSize: 12.5)),
          ),
        ];
      case _Step.register:
        return <Widget>[
          _accountHeader(),
          const SizedBox(height: 16),
          _label('الاسم (إجباري)'),
          TextField(
            controller: _name,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(hintText: 'أدخل اسمك الكريم'),
          ),
          const SizedBox(height: 14),
          _avatarPicker(),
          const SizedBox(height: 14),
          _label('الجنس'),
          Row(
            children: <Widget>[
              Expanded(child: _genderChip('ذكر', 'male')),
              const SizedBox(width: 10),
              Expanded(child: _genderChip('أنثى', 'female')),
            ],
          ),
          const SizedBox(height: 14),
          _label('اختر كود تعريفي (PIN) من 6 أرقام'),
          PinBoxes(controller: _pin, enabled: !_busy),
          const SizedBox(height: 14),
          _label('انستجرام (إجباري)'),
          TextField(
            controller: _instagram,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: 'اكتب يوزر الانستجرام أو الرابط'),
          ),
          _hint('مهم: يفضل كتابة اليوزر مثل @username أو رابط الحساب.'),
          const SizedBox(height: 14),
          _label('واتساب (اختياري)'),
          TextField(
            controller: _whatsapp,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(hintText: 'اكتب رقم الواتساب (بدون كود الدولة)'),
          ),
          _hint('(اختياري لاستعادة الحساب)'),
          const SizedBox(height: 20),
          _submit('إنشاء الحساب', _submitRegister),
          TextButton(
            onPressed: _busy ? null : () => _go(_Step.phone),
            child: const Text('رجوع', style: TextStyle(color: Brand.textDim, fontSize: 12.5)),
          ),
        ];
      case _Step.registerOtp:
        return <Widget>[
          _accountHeader(),
          const SizedBox(height: 16),
          _label('كود التأكيد'),
          PinBoxes(controller: _code, autofocus: true, enabled: !_busy),
          const SizedBox(height: 18),
          _submit('تأكيد', _submitRegisterOtp),
          TextButton(
            onPressed: _busy ? null : () => _go(_Step.register),
            child: const Text('رجوع', style: TextStyle(color: Brand.textDim, fontSize: 12.5)),
          ),
        ];
      case _Step.forgot:
      case _Step.forgotOtp:
        return <Widget>[
          _accountHeader(),
          const SizedBox(height: 16),
          if (_step == _Step.forgotOtp) ...<Widget>[
            _label('كود التأكيد المرسل إلى رقمك'),
            PinBoxes(controller: _code, autofocus: true, enabled: !_busy),
            const SizedBox(height: 14),
            _label('الكود التعريفي الجديد (6 أرقام)'),
            PinBoxes(controller: _newPin, enabled: !_busy),
            const SizedBox(height: 18),
            _submit('حفظ الكود الجديد', _submitReset),
          ] else ...<Widget>[
            Text(
              'سنرسل كود تأكيد إلى رقمك ثم تختار كوداً تعريفياً جديداً.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: Brand.fontFamily, fontSize: 13, color: Brand.textDim, height: 1.6),
            ),
            const SizedBox(height: 16),
            _submit('إرسال كود التأكيد', _requestReset),
          ],
          TextButton(
            onPressed: _busy ? null : () => _go(_Step.pin),
            child: const Text('رجوع', style: TextStyle(color: Brand.textDim, fontSize: 12.5)),
          ),
        ];
    }
  }

  Widget _accountHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0x0DFFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x14FFFFFF)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'الحساب المطلوب تسجيل الدخول له:',
                  style: TextStyle(fontFamily: Brand.fontFamily, fontSize: 11, color: Color(0xFF888888)),
                ),
                const SizedBox(height: 2),
                Text(
                  _fullPhone,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontFamily: Brand.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Brand.gold,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _busy ? null : () => _go(_Step.phone),
            child: const Text('تغيير الرقم', style: TextStyle(fontSize: 12, color: Color(0xFFBBBBBB))),
          ),
        ],
      ),
    );
  }

  Widget _genderChip(String label, String value) {
    final selected = _gender == value;
    return InkWell(
      onTap: () => setState(() => _gender = value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? const Color(0x338B0000) : Brand.field,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? Brand.maroonBright : Brand.line, width: 1.6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: Brand.fontFamily,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? Colors.white : Brand.textDim,
          ),
        ),
      ),
    );
  }

  Widget _avatarPicker() {
    final hasAvatar = _avatar != null;
    return InkWell(
      onTap: _busy ? null : _pickAvatar,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: hasAvatar ? const Color(0x268B0000) : Brand.field,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasAvatar ? Brand.maroonBright : Brand.line,
            style: hasAvatar ? BorderStyle.solid : BorderStyle.solid,
            width: 1.6,
          ),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF2A2A2A),
                image: hasAvatar
                    ? DecorationImage(image: MemoryImage(Uint8List.fromList(_avatar!)), fit: BoxFit.cover)
                    : null,
              ),
              child: hasAvatar
                  ? null
                  : const Icon(Icons.person_outline_rounded, color: Brand.textDim),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    hasAvatar ? 'تم اختيار الصورة' : 'يجب وضع صورة لبروفايلك للمتابعة',
                    style: const TextStyle(
                      fontFamily: Brand.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hasAvatar ? 'اضغط لتغييرها' : 'اضغط لاختيار صورة',
                    style: const TextStyle(fontFamily: Brand.fontFamily, fontSize: 11.5, color: Brand.gold),
                  ),
                ],
              ),
            ),
            const Icon(Icons.photo_camera_rounded, color: Brand.gold, size: 20),
          ],
        ),
      ),
    );
  }
}

class _CountrySheet extends StatelessWidget {
  const _CountrySheet({required this.selected});

  final Country selected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Text(
                'اختر الدولة',
                style: TextStyle(
                  fontFamily: Brand.fontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: kCountries.length,
                itemBuilder: (context, index) {
                  final country = kCountries[index];
                  final isSelected = country.dial == selected.dial;
                  return ListTile(
                    onTap: () => Navigator.of(context).pop(country),
                    leading: Container(
                      width: 38,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0x1AFFD700),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0x33FFD700)),
                      ),
                      child: Text(
                        country.badge,
                        style: const TextStyle(
                          fontFamily: Brand.fontFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: Brand.gold,
                        ),
                      ),
                    ),
                    title: Text(
                      country.label,
                      style: const TextStyle(fontFamily: Brand.fontFamily, fontSize: 14),
                    ),
                    trailing: Text(
                      country.dial,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontFamily: Brand.fontFamily,
                        color: isSelected ? Brand.gold : Brand.textDim,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// The site's wordmark: a crescent, the name, and the domain in gold.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Icon(Icons.nightlight_round, color: Brand.gold, size: 26),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(
                text: 'RAMADANS',
                style: TextStyle(color: Colors.white),
              ),
              TextSpan(
                text: '.SITE',
                style: TextStyle(color: Brand.gold),
              ),
            ],
          ),
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontFamily: Brand.fontFamily,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 2.2,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: 54,
          height: 2,
          decoration: BoxDecoration(
            gradient: Brand.goldEdge,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }
}
