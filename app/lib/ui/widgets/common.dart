import 'package:flutter/material.dart';
import 'package:obd_core/obd_core.dart';

import '../fmt.dart';
import '../theme.dart';
import 'smooth.dart';

/// 10 segmentos: 4 na cor de destaque, 3 âmbar, 3 vermelhos.
class ShiftLights extends StatelessWidget {
  const ShiftLights({super.key, required this.lit, required this.accent, this.height = 10, this.gap = 4});

  final int lit;
  final Color accent;
  final double height;
  final double gap;

  static Color colorOf(int index, Color accent) => index < 4 ? accent : (index < 7 ? RsColors.warn : RsColors.danger);

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Luzes de troca de marcha: $lit de 10',
        child: Row(
          children: [
            for (var i = 0; i < 10; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(
                child: Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: i < lit ? colorOf(i, accent) : RsColors.ledOff,
                    borderRadius: BorderRadius.circular(height > 12 ? 3 : 2),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

/// Card de um sensor: rótulo, valor, unidade, barra e o aviso de atraso ("há 4 s").
class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.status,
    required this.accent,
    this.label,
    this.valueSize = 32,
    this.labelSize = 11,
    this.showBar = true,
    this.radius = 12,
    this.padding = const EdgeInsets.fromLTRB(12, 10, 12, 10),
    this.spread = false,
  });

  final SensorStatus? status;
  final Color accent;
  final String? label;
  final double valueSize;
  final double labelSize;
  final bool showBar;
  final double radius;
  final EdgeInsets padding;

  /// Distribui o conteúdo na altura toda (cards altos da central).
  final bool spread;

  @override
  Widget build(BuildContext context) {
    final s = status;
    final def = s?.def;
    final stale = s?.freshness == SensorFreshness.stale;
    final unsupported = s?.freshness == SensorFreshness.unsupported;
    final valueColor = stale ? RsColors.muted : RsColors.text;
    final fraction = s == null || !s.hasValue || def == null ? 0.0 : ((s.value! - def.min) / (def.max - def.min)).clamp(0.0, 1.0);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: RsColors.surface,
        border: Border.all(color: stale ? RsColors.warnBorder : RsColors.border),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: spread ? MainAxisAlignment.spaceBetween : MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Expanded(
                child: Text((label ?? def?.label ?? '').toUpperCase(),
                    style: RsText.label(labelSize), overflow: TextOverflow.ellipsis),
              ),
              if (stale && s?.ageMs != null)
                Text(fmtAge(s!.ageMs!), style: RsText.label(labelSize - 1, color: RsColors.warn, spacing: .5)),
            ],
          ),
          const SizedBox(height: 4),
          if (unsupported)
            // Uma linha: em cartão estreito (360 dp) ou fonte do sistema grande, quebrar estoura a altura do cartão.
            Text('Não suportado',
                style: RsText.body(valueSize * .42, color: RsColors.muted), maxLines: 1, overflow: TextOverflow.ellipsis)
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: Smooth(
                    value: s != null && s.hasValue ? s.value : null,
                    duration: smoothDuration(s),
                    builder: (context, v) => Text(
                      v == null || def == null ? '—' : fmtValue(def, v),
                      style: RsText.number(valueSize, color: valueColor),
                      maxLines: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(def?.unit ?? '', style: RsText.body(valueSize * .44, color: stale ? RsColors.muted2 : RsColors.muted)),
              ],
            ),
          if (showBar) ...[
            SizedBox(height: spread ? 0 : 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                height: valueSize > 50 ? 6 : 4,
                child: Stack(
                  children: [
                    const Positioned.fill(child: ColoredBox(color: RsColors.border)),
                    Smooth(
                      value: fraction,
                      duration: smoothDuration(s),
                      builder: (context, f) => FractionallySizedBox(
                        widthFactor: f ?? 0,
                        child: ColoredBox(color: stale ? const Color(0xFF5A4A20) : accent),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Número de um sensor animando entre as leituras. Rotação de 10 em 10, como num painel de verdade.
class LiveNumber extends StatelessWidget {
  const LiveNumber(this.status, {super.key, required this.style, this.empty = '--'});

  final SensorStatus? status;
  final TextStyle style;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final s = status;
    return Smooth(
      value: s != null && s.hasValue ? s.value : null,
      duration: smoothDuration(s),
      builder: (context, v) {
        if (v == null || s == null) return Text(empty, style: style);
        final shown = s.def == Pids.rpm ? (v / 10).round() * 10.0 : v;
        return Text(fmtValue(s.def, shown), style: style, maxLines: 1);
      },
    );
  }
}

/// Faixa "sem adaptador" com o botão de conectar, para quando não há conexão.
class ConnectBanner extends StatelessWidget {
  const ConnectBanner({super.key, required this.snapshot, required this.running, required this.onConnect});

  final VehicleSnapshot snapshot;
  final bool running;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    if (snapshot.status.phase.isConnected) return const SizedBox.shrink();
    final message = running ? (snapshot.status.message ?? 'Conectando…') : 'Nenhum adaptador conectado';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: RsColors.surface,
        border: Border.all(color: running ? RsColors.warnBorder : RsColors.chipBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(running ? Icons.sync : Icons.bluetooth_disabled, color: running ? RsColors.warn : RsColors.muted, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: RsText.body(14, color: RsColors.text2), maxLines: 2, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onConnect,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              textStyle: RsText.label(13, spacing: 1, weight: FontWeight.w600),
            ),
            child: Text(running ? 'AJUSTAR' : 'CONECTAR'),
          ),
        ],
      ),
    );
  }
}

/// "ELM327 · 4,8 Hz" com a bolinha de estado.
class ConnectionChip extends StatelessWidget {
  const ConnectionChip({super.key, required this.snapshot, this.onTap, this.height = 40, this.fontSize = 13});

  final VehicleSnapshot snapshot;
  final VoidCallback? onTap;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final phase = snapshot.status.phase;
    final (color, text) = switch (phase) {
      _ when phase.isConnected => (RsColors.ok, 'ELM327 · ${fmtNum(snapshot.totalHz, 1)} Hz'),
      ConnectionPhase.connecting || ConnectionPhase.initializing => (RsColors.warn, 'Conectando…'),
      ConnectionPhase.noEcu => (RsColors.warn, 'Sem ECU'),
      _ => (RsColors.danger, 'Desconectado'),
    };
    return Semantics(
      button: onTap != null,
      label: 'Conexão: $text',
      child: Material(
        color: RsColors.surface,
        shape: StadiumBorder(side: const BorderSide(color: RsColors.chipBorder)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(text,
                      style: RsText.label(fontSize, color: RsColors.text2, spacing: .5), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Logo "RS MONITOR".
class RsLogo extends StatelessWidget {
  const RsLogo({super.key, required this.accent, this.size = 20});

  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text('RS', style: RsText.label(size, color: RsColors.text, spacing: 1, weight: FontWeight.w600)),
          const SizedBox(width: 6),
          Text('MONITOR', style: RsText.label(size, color: accent, spacing: 1)),
        ],
      );
}

/// Cabeçalho de seção ("CÓDIGOS ATIVOS").
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.padding = const EdgeInsets.fromLTRB(16, 18, 16, 8)});

  final String text;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(padding: padding, child: Text(text, style: RsText.label(12)));
}

/// Caixa padrão (fundo de superfície com borda).
class RsBox extends StatelessWidget {
  const RsBox({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.margin, this.color, this.borderColor, this.radius = 14});

  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets? margin;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? RsColors.surface,
          border: Border.all(color: borderColor ?? RsColors.border),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: child,
      );
}

/// Botão grande de ação principal ("LER CÓDIGOS", "ARMAR MEDIÇÃO").
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.color, this.foreground, this.height = 56});

  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final Color? foreground;
  final double height;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: color ?? accent,
          foregroundColor: foreground ?? const Color(0xFF02060C),
          disabledBackgroundColor: RsColors.border,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: RsText.label(16, spacing: 2, weight: FontWeight.w600),
        ),
        onPressed: onPressed,
        child: Text(label),
      ),
    );
  }
}

/// Grupo de opções do design (30 s / 2 min / Sessão).
class SegmentPicker<T> extends StatelessWidget {
  const SegmentPicker({super.key, required this.values, required this.selected, required this.label, required this.onChanged});

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: RsColors.surface,
        border: Border.all(color: RsColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (final v in values)
            Expanded(
              child: Material(
                color: v == selected ? const Color(0xFF0B1A2E) : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                  side: BorderSide(color: v == selected ? accent : Colors.transparent),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: onChanged == null ? null : () => onChanged!(v),
                  child: Center(
                    child: Text(label(v),
                        style: RsText.label(13, color: v == selected ? accent : RsColors.muted, spacing: 1)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
