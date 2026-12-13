import 'package:flutter/material.dart';

import '../editor_controller.dart';
import '../widgets/controls.dart';
import 'inspector.dart';

class LayersPanel extends StatelessWidget {
  const LayersPanel({super.key, required this.c});
  final EditorController c;

  @override
  Widget build(BuildContext context) {
    final layers = c.project.layers.reversed.toList();
    if (layers.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Your canvas is empty.\nAdd text, particles, shapes, 3D objects or interactive elements from Insert.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
        ),
      );
    }
    return ReorderableListView.builder(
      padding: const EdgeInsets.all(8),
      buildDefaultDragHandles: false,
      itemCount: layers.length,
      onReorder: c.reorderTopFirst,
      itemBuilder: (context, i) {
        final l = layers[i];
        final sel = l.id == c.selectedId;
        return Padding(
          key: ValueKey(l.id),
          padding: const EdgeInsets.only(bottom: 4),
          child: Material(
            color: sel ? AppColors.accent.withValues(alpha: 0.16) : AppColors.panel2,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => c.select(l.id),
              child: Container(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: sel ? AppColors.accent : Colors.transparent),
                ),
                child: Row(children: [
                  ReorderableDragStartListener(
                    index: i,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(Icons.drag_indicator, size: 16, color: AppColors.muted),
                    ),
                  ),
                  Icon(layerIcon(l.type), size: 16, color: l.visible ? AppColors.text : AppColors.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: l.visible ? AppColors.text : AppColors.muted),
                    ),
                  ),
                  IconBtn(
                    icon: l.visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    size: 15,
                    tooltip: l.visible ? 'Hide' : 'Show',
                    onTap: () => c.edit(() => l.visible = !l.visible),
                  ),
                  IconBtn(
                    icon: l.locked ? Icons.lock : Icons.lock_open,
                    size: 15,
                    active: l.locked,
                    tooltip: l.locked ? 'Unlock' : 'Lock',
                    onTap: () => c.edit(() => l.locked = !l.locked),
                  ),
                  PopupMenuButton<String>(
                    color: AppColors.panel2,
                    iconSize: 16,
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.more_vert, size: 16, color: AppColors.muted),
                    onSelected: (v) {
                      switch (v) {
                        case 'dup':
                          c.duplicateLayer(l.id);
                        case 'front':
                          c.bringToFront(l.id);
                        case 'back':
                          c.sendToBack(l.id);
                        case 'del':
                          c.deleteLayer(l.id);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'dup', child: Text('Duplicate')),
                      PopupMenuItem(value: 'front', child: Text('Bring to front')),
                      PopupMenuItem(value: 'back', child: Text('Send to back')),
                      PopupMenuItem(value: 'del', child: Text('Delete')),
                    ],
                  ),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}
