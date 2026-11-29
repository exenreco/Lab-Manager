import 'package:flutter/material.dart';

import 'ui.dart';

class MobileFooter extends StatefulWidget {
  final int selected;
  final ValueChanged<int> onSelected;
  final List<String> labels, glyphs;
  final VoidCallback addDevice, scanNetwork, scanQr, addTerminal;
  const MobileFooter({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.labels,
    required this.glyphs,
    required this.addDevice,
    required this.scanNetwork,
    required this.scanQr,
    required this.addTerminal,
  });
  @override
  State<MobileFooter> createState() => _MobileFooterState();
}

class _MobileFooterState extends State<MobileFooter> {
  bool _expanded = false;
  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 320);
    final actions = [
      ('Add Device', 'plus', widget.addDevice),
      ('Scan network', 'network', widget.scanNetwork),
      ('Scan QR', 'radar', widget.scanQr),
      ('New terminal', 'terminal', widget.addTerminal),
    ];
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: duration,
            curve: Curves.easeInOutCubic,
            alignment: Alignment.bottomCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: surface,
                      shape: RoundedRectangleBorder(
                        side: const BorderSide(color: line),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: MediaQuery.sizeOf(context).height * .35,
                          ),
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final action in actions)
                                  ListTile(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    leading: Glyph(action.$2, color: green),
                                    title: Text(action.$1),
                                    onTap: () {
                                      setState(() => _expanded = false);
                                      action.$3();
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 60,
                  decoration: BoxDecoration(
                    color: navigation,
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(color: line),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 18,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(5),
                  child: LayoutBuilder(
                    builder: (context, constraints) => Stack(
                      children: [
                        AnimatedAlign(
                          duration: duration,
                          curve: Curves.easeInOutCubic,
                          alignment: Alignment(
                            -1 +
                                2 *
                                    widget.selected /
                                    (widget.labels.length - 1),
                            0,
                          ),
                          child: Container(
                            width: constraints.maxWidth / widget.labels.length,
                            decoration: BoxDecoration(
                              color: surface,
                              borderRadius: BorderRadius.circular(26),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (var i = 0; i < widget.labels.length; i++)
                              Expanded(
                                child: Semantics(
                                  selected: i == widget.selected,
                                  child: IconButton(
                                    tooltip: widget.labels[i],
                                    onPressed: () {
                                      setState(() => _expanded = false);
                                      widget.onSelected(i);
                                    },
                                    icon: Glyph(
                                      widget.glyphs[i],
                                      color: i == widget.selected
                                          ? green
                                          : Colors.grey,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: line),
                ),
                child: IconButton(
                  tooltip: _expanded
                      ? 'Close quick actions'
                      : 'Open quick actions',
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: AnimatedRotation(
                    turns: _expanded ? .125 : 0,
                    duration: duration,
                    curve: Curves.easeInOutCubic,
                    child: const Glyph('plus', size: 26),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
