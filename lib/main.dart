import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';

void main() => runApp(const CrashGameApp());

class CrashGameApp extends StatelessWidget {
  const CrashGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'HashRise Crash',
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff48c78e),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xff101418),
        useMaterial3: true,
      ),
      home: const CrashGameScreen(),
    );
  }
}

class CrashGameScreen extends StatefulWidget {
  const CrashGameScreen({super.key});

  @override
  State<CrashGameScreen> createState() => _CrashGameScreenState();
}

class _CrashGameScreenState extends State<CrashGameScreen> {
  final _betController = TextEditingController(text: '25');
  final _autoController = TextEditingController(text: '2.00');
  final _clientSeedController = TextEditingController(text: 'mac-phone-demo');
  final _random = Random.secure();

  Timer? _timer;
  DateTime? _startedAt;
  double _balance = 1000;
  int _nonce = 0;
  String _serverSeed = '';
  String _serverHash = '--';
  String _roundHash = '--';
  double _crashAt = 1;
  double _multiplier = 1;
  double _activeBet = 0;
  double _autoCashout = 2;
  bool _running = false;
  bool _cashedOut = false;
  String _status = 'Place your bet';
  String _lastResult = '--';
  final List<double> _history = [];

  @override
  void initState() {
    super.initState();
    _newSeed();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _betController.dispose();
    _autoController.dispose();
    _clientSeedController.dispose();
    super.dispose();
  }

  void _newSeed() {
    final bytes = List<int>.generate(24, (_) => _random.nextInt(256));
    _serverSeed = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    setState(() {
      _serverHash = sha256Hex(_serverSeed);
      _roundHash = '--';
      _nonce = 0;
      _history.clear();
      _lastResult = '--';
    });
  }

  double get _betAmount {
    final value = double.tryParse(_betController.text) ?? 1;
    return value.clamp(1, 100000).toDouble();
  }

  double get _autoAmount {
    final value = double.tryParse(_autoController.text) ?? 2;
    return value.clamp(1.01, 100000).toDouble();
  }

  double get _potentialWin {
    if (_running) return _activeBet * _multiplier;
    return _betAmount * _autoAmount;
  }

  void _placeBetOrCashOut() {
    if (_running) {
      _cashOut(auto: false);
      return;
    }

    final bet = _betAmount;
    if (bet > _balance) {
      setState(() => _status = 'Not enough balance');
      return;
    }

    final clientSeed = _clientSeedController.text.trim().isEmpty
        ? 'default-client'
        : _clientSeedController.text.trim();
    final hash = sha256Hex('$_serverSeed:$clientSeed:$_nonce');

    setState(() {
      _roundHash = hash;
      _crashAt = crashFromHash(hash);
      _nonce += 1;
      _balance -= bet;
      _activeBet = bet;
      _autoCashout = _autoAmount;
      _multiplier = 1;
      _running = true;
      _cashedOut = false;
      _status = 'Flying';
      _startedAt = DateTime.now();
    });

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
  }

  void _tick() {
    final startedAt = _startedAt;
    if (startedAt == null) return;

    final seconds = DateTime.now().difference(startedAt).inMilliseconds / 1000;
    final nextMultiplier = max(1.0, pow(1.18, seconds * 3.35).toDouble());

    if (!_cashedOut && nextMultiplier >= _autoCashout) {
      _cashOut(auto: true, atMultiplier: nextMultiplier);
    }

    if (nextMultiplier >= _crashAt) {
      _finishRound();
      return;
    }

    setState(() => _multiplier = nextMultiplier);
  }

  void _cashOut({required bool auto, double? atMultiplier}) {
    if (!_running || _cashedOut) return;
    final cashoutMultiplier = atMultiplier ?? _multiplier;
    setState(() {
      _cashedOut = true;
      _balance += _activeBet * cashoutMultiplier;
      _status = auto ? 'Auto cashed out' : 'Cashed out';
    });
  }

  void _finishRound() {
    _timer?.cancel();
    setState(() {
      _multiplier = _crashAt;
      _running = false;
      _lastResult = '${_crashAt.toStringAsFixed(2)}x';
      _status = _cashedOut ? 'Round ended' : 'Crashed';
      _history.insert(0, _crashAt);
      if (_history.length > 12) _history.removeLast();
      _activeBet = 0;
    });
  }

  void _resetBank() {
    _timer?.cancel();
    setState(() {
      _balance = 1000;
      _running = false;
      _cashedOut = false;
      _activeBet = 0;
      _multiplier = 1;
      _status = 'Place your bet';
    });
  }

  void _refreshInputs() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff101418), Color(0xff151b20), Color(0xff241a19)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 920;
              final content = wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _GameCard(state: this)),
                        const SizedBox(width: 16),
                        SizedBox(width: 340, child: _SidePanel(state: this)),
                      ],
                    )
                  : ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        _GameCard(state: this),
                        const SizedBox(height: 12),
                        _SidePanel(state: this),
                      ],
                    );

              return Padding(
                padding: EdgeInsets.all(wide ? 22 : 12),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: content,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.state});

  final _CrashGameScreenState state;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 620;
    return DecoratedBox(
      decoration: panelDecoration,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stage = _CrashStage(
            multiplier: state._multiplier,
            status: state._status,
            crashed: !state._running && state._status == 'Crashed',
            won: state._cashedOut,
            history: state._history,
          );

          return Column(
            mainAxisSize: constraints.hasBoundedHeight
                ? MainAxisSize.max
                : MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(18),
                child: compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _TitleBlock(),
                          const SizedBox(height: 12),
                          _BalancePill(balance: state._balance),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const _TitleBlock(),
                          _BalancePill(balance: state._balance),
                        ],
                      ),
              ),
              const Divider(height: 1, color: Color(0xff33404b)),
              if (constraints.hasBoundedHeight)
                Expanded(child: stage)
              else
                SizedBox(height: compact ? 360 : 460, child: stage),
              const Divider(height: 1, color: Color(0xff33404b)),
              _Controls(state: state),
            ],
          );
        },
      ),
    );
  }
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SHA-256 provably fair',
          style: TextStyle(
            color: Color(0xff94a3ad),
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        SizedBox(height: 5),
        Text(
          'HashRise Crash',
          style: TextStyle(
            fontSize: 30,
            height: 1,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _BalancePill extends StatelessWidget {
  const _BalancePill({required this.balance});

  final double balance;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 170,
      padding: const EdgeInsets.all(12),
      decoration: fieldDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const Text('Balance', style: labelStyle),
          Text(
            money(balance),
            style: const TextStyle(
              color: Color(0xfff5c35b),
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _CrashStage extends StatelessWidget {
  const _CrashStage({
    required this.multiplier,
    required this.status,
    required this.crashed,
    required this.won,
    required this.history,
  });

  final double multiplier;
  final String status;
  final bool crashed;
  final bool won;
  final List<double> history;

  @override
  Widget build(BuildContext context) {
    final color = crashed
        ? const Color(0xffff5f68)
        : won
        ? const Color(0xff49d68c)
        : Colors.white;

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _CrashPainter(multiplier: multiplier, crashed: crashed),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  status.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xff94a3ad),
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${multiplier.toStringAsFixed(2)}x',
                    style: TextStyle(
                      color: color,
                      fontSize: 112,
                      height: .88,
                      fontWeight: FontWeight.w900,
                      shadows: const [
                        Shadow(
                          blurRadius: 28,
                          color: Colors.black54,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: history.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final value = history[index];
                  final chipColor = value >= 5
                      ? const Color(0xfff5c35b)
                      : value >= 2
                      ? const Color(0xff49d68c)
                      : const Color(0xff94a3ad);
                  return Container(
                    width: 70,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${value.toStringAsFixed(2)}x',
                      style: TextStyle(
                        color: chipColor,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.state});

  final _CrashGameScreenState state;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 700;
    final fields = [
      _InputField(
        label: 'Bet Amount',
        controller: state._betController,
        onChanged: state._refreshInputs,
      ),
      _InputField(
        label: 'Auto Cash Out',
        controller: state._autoController,
        onChanged: state._refreshInputs,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(18),
      child: compact
          ? Column(
              children: [
                ...fields.map(
                  (field) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: field,
                  ),
                ),
                Row(
                  children: [
                    Expanded(child: _PrimaryButton(state: state)),
                    const SizedBox(width: 12),
                    _ResetButton(onPressed: state._resetBank),
                  ],
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: fields[0]),
                const SizedBox(width: 12),
                Expanded(child: fields[1]),
                const SizedBox(width: 12),
                SizedBox(width: 190, child: _PrimaryButton(state: state)),
                const SizedBox(width: 12),
                _ResetButton(onPressed: state._resetBank),
              ],
            ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.state});

  final _CrashGameScreenState state;

  @override
  Widget build(BuildContext context) {
    final running = state._running;
    final label = running
        ? 'Cash Out ${money(state._potentialWin)}'
        : 'Bet ${money(state._betAmount)}';
    return FilledButton(
      onPressed: state._placeBetOrCashOut,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: running
            ? const Color(0xfff5c35b)
            : const Color(0xff49d68c),
        foregroundColor: const Color(0xff06140d),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontWeight: FontWeight.w900),
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

class _ResetButton extends StatelessWidget {
  const _ResetButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 86,
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: Color(0xff33404b)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: const Text('Reset'),
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.label,
    required this.controller,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: labelStyle),
        const SizedBox(height: 7),
        TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: inputDecoration,
          onChanged: (_) => onChanged?.call(),
        ),
      ],
    );
  }
}

class _SidePanel extends StatelessWidget {
  const _SidePanel({required this.state});

  final _CrashGameScreenState state;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: panelDecoration,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _StatTile(label: 'Round', value: '${state._nonce}'),
            const SizedBox(height: 10),
            _StatTile(label: 'Last Result', value: state._lastResult),
            const SizedBox(height: 10),
            _StatTile(
              label: 'Potential Win',
              value: money(state._potentialWin),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Fairness Check',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: state._newSeed,
                  child: const Text('New seed'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _InputField(
              label: 'Client Seed',
              controller: state._clientSeedController,
            ),
            const SizedBox(height: 16),
            _ProofValue(label: 'Server Seed Hash', value: state._serverHash),
            _ProofValue(label: 'Nonce', value: '${state._nonce}'),
            _ProofValue(label: 'Round SHA-256', value: state._roundHash),
            const SizedBox(height: 14),
            const Text(
              'Demo game only. No real money, accounts, deposits, or withdrawals.',
              style: TextStyle(
                color: Color(0xff94a3ad),
                height: 1.45,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: fieldDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: labelStyle),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

class _ProofValue extends StatelessWidget {
  const _ProofValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: labelStyle),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: fieldDecoration,
            child: Text(
              value,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: Color(0xffd9e2e7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CrashPainter extends CustomPainter {
  const _CrashPainter({required this.multiplier, required this.crashed});

  final double multiplier;
  final bool crashed;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xff111820);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: .08)
      ..strokeWidth = 1;

    for (double x = 44; x < size.width; x += 72) {
      canvas.drawLine(Offset(x, 20), Offset(x, size.height - 46), gridPaint);
    }
    for (double y = 44; y < size.height - 46; y += 58) {
      canvas.drawLine(Offset(34, y), Offset(size.width - 24, y), gridPaint);
    }

    final padX = 44.0;
    final padBottom = 62.0;
    final maxX = size.width - padX - 34;
    final maxY = size.height - padBottom - 30;
    final progress = (log(multiplier) / log(max(2.2, multiplier + 2))).clamp(
      .06,
      1.0,
    );
    final endX = padX + maxX * progress;
    final endY =
        size.height -
        padBottom -
        maxY * (log(multiplier) / log(14)).clamp(0, .88);
    final path = Path()
      ..moveTo(padX, size.height - padBottom)
      ..quadraticBezierTo(
        size.width * .38,
        size.height - padBottom - maxY * .08,
        endX,
        endY,
      );

    final curvePaint = Paint()
      ..shader =
          LinearGradient(
            colors: crashed
                ? const [Color(0xffff5f68), Color(0xfff5c35b)]
                : const [Color(0xff4bc5e8), Color(0xff49d68c)],
          ).createShader(
            Rect.fromPoints(
              Offset(padX, endY),
              Offset(endX, size.height - padBottom),
            ),
          )
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawPath(path, curvePaint);
    canvas.drawCircle(
      Offset(endX, endY),
      9,
      Paint()
        ..color = crashed ? const Color(0xffff5f68) : const Color(0xfff5c35b),
    );

    final labelPainter = TextPainter(textDirection: TextDirection.ltr);
    labelPainter.text = const TextSpan(
      text: '1.00x',
      style: TextStyle(
        color: Color(0x99f5f7f8),
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
    labelPainter.layout();
    labelPainter.paint(canvas, Offset(padX - 4, size.height - 32));
  }

  @override
  bool shouldRepaint(covariant _CrashPainter oldDelegate) {
    return oldDelegate.multiplier != multiplier ||
        oldDelegate.crashed != crashed;
  }
}

String money(double value) => '\$${value.toStringAsFixed(2)}';

const labelStyle = TextStyle(color: Color(0xff94a3ad), fontSize: 12);

final inputDecoration = InputDecoration(
  filled: true,
  fillColor: const Color(0xff0f151b),
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide.none,
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: Color(0xff33404b)),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: Color(0xff4bc5e8)),
  ),
);

final panelDecoration = BoxDecoration(
  color: const Color(0xdd171d23),
  border: Border.all(color: Colors.white.withValues(alpha: .08)),
  borderRadius: BorderRadius.circular(8),
  boxShadow: const [
    BoxShadow(color: Colors.black38, blurRadius: 40, offset: Offset(0, 18)),
  ],
);

final fieldDecoration = BoxDecoration(
  color: const Color(0xff1f2730),
  border: Border.all(color: const Color(0xff33404b)),
  borderRadius: BorderRadius.circular(8),
);

double crashFromHash(String hash) {
  final slice = hash.substring(0, 13);
  final number = int.parse(slice, radix: 16);
  const maxValue = 0x1fffffffffffff;
  if (number % 33 == 0) return 1;
  final raw = (100 * maxValue - number) / (maxValue - number);
  return max(1, raw.floor() / 100);
}

String sha256Hex(String input) {
  final bytes = Uint8List.fromList(utf8.encode(input));
  final paddedLength = ((bytes.length + 9 + 63) ~/ 64) * 64;
  final padded = Uint8List(paddedLength)..setRange(0, bytes.length, bytes);
  padded[bytes.length] = 0x80;
  ByteData.view(padded.buffer).setUint32(paddedLength - 4, bytes.length * 8);

  final hash = <int>[
    0x6a09e667,
    0xbb67ae85,
    0x3c6ef372,
    0xa54ff53a,
    0x510e527f,
    0x9b05688c,
    0x1f83d9ab,
    0x5be0cd19,
  ];
  const constants = <int>[
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];

  for (var offset = 0; offset < padded.length; offset += 64) {
    final words = List<int>.filled(64, 0);
    final chunk = ByteData.sublistView(padded, offset, offset + 64);
    for (var i = 0; i < 16; i++) {
      words[i] = chunk.getUint32(i * 4);
    }
    for (var i = 16; i < 64; i++) {
      final s0 =
          _rotr(words[i - 15], 7) ^
          _rotr(words[i - 15], 18) ^
          (words[i - 15] >> 3);
      final s1 =
          _rotr(words[i - 2], 17) ^
          _rotr(words[i - 2], 19) ^
          (words[i - 2] >> 10);
      words[i] = (words[i - 16] + s0 + words[i - 7] + s1) & 0xffffffff;
    }

    var a = hash[0];
    var b = hash[1];
    var c = hash[2];
    var d = hash[3];
    var e = hash[4];
    var f = hash[5];
    var g = hash[6];
    var h = hash[7];

    for (var i = 0; i < 64; i++) {
      final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
      final ch = (e & f) ^ (~e & g);
      final temp1 = (h + s1 + ch + constants[i] + words[i]) & 0xffffffff;
      final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = (s0 + maj) & 0xffffffff;
      h = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xffffffff;
    }

    hash[0] = (hash[0] + a) & 0xffffffff;
    hash[1] = (hash[1] + b) & 0xffffffff;
    hash[2] = (hash[2] + c) & 0xffffffff;
    hash[3] = (hash[3] + d) & 0xffffffff;
    hash[4] = (hash[4] + e) & 0xffffffff;
    hash[5] = (hash[5] + f) & 0xffffffff;
    hash[6] = (hash[6] + g) & 0xffffffff;
    hash[7] = (hash[7] + h) & 0xffffffff;
  }

  return hash.map((value) => value.toRadixString(16).padLeft(8, '0')).join();
}

int _rotr(int value, int amount) {
  return ((value >> amount) | (value << (32 - amount))) & 0xffffffff;
}
