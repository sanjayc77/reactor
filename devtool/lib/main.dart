// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:typed_data';
import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const ReactorDevToolsExtension());
}

class ReactorDevToolsExtension extends StatelessWidget {
  const ReactorDevToolsExtension({super.key});

  @override
  Widget build(BuildContext context) {
    return const DevToolsExtension(
      child: ReactorInspector(),
    );
  }
}

class ReactorInspector extends StatefulWidget {
  const ReactorInspector({super.key});

  @override
  State<ReactorInspector> createState() => _ReactorInspectorState();
}

class _ReactorInspectorState extends State<ReactorInspector> {
  List<Map<String, dynamic>> _reconcilers = [];
  String? _selectedReconcilerId;

  Map<String, dynamic>? _treeData;
  Map<String, dynamic>? _selectedNode;
  bool _loading = false;
  String? _error;

  final Set<int> _expandedNodeIds = {};
  bool _isCaptureAvailable = false;

  // Screenshot capture state
  bool _capturing = false;
  Uint8List? _capturedImageBytes;
  String? _captureError;

  @override
  void initState() {
    super.initState();
    serviceManager.isolateManager.mainIsolate.addListener(_onIsolateChanged);
    _refresh();
  }

  @override
  void dispose() {
    serviceManager.isolateManager.mainIsolate.removeListener(_onIsolateChanged);
    super.dispose();
  }

  void _onIsolateChanged() {
    _selectedReconcilerId = null;
    _reconcilers = [];
    _selectedNode = null;
    _capturedImageBytes = null;
    _captureError = null;
    _refresh();
  }

  Future<void> _refresh() async {
    final service = serviceManager.service;
    final isolateId = serviceManager.isolateManager.mainIsolate.value?.id;

    if (service == null || isolateId == null) {
      setState(() {
        _error = 'Waiting for app connection...';
        _treeData = null;
        _reconcilers = [];
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // 1. Fetch available RPC extensions to check if capture is supported
      final isolate = await service.getIsolate(isolateId);
      _isCaptureAvailable =
          isolate.extensionRPCs?.contains('ext.reactor.captureComponent') ??
              false;

      // 2. Fetch the list of active reconcilers
      final recsResponse = await service.callServiceExtension(
        'ext.reactor.getReconcilers',
        isolateId: isolateId,
      );

      final recsList = recsResponse.json?['reconcilers'] as List<dynamic>?;
      _reconcilers =
          recsList?.map((e) => Map<String, dynamic>.from(e)).toList() ?? [];

      if (_reconcilers.isEmpty) {
        throw StateError(
            'No active Reactor Reconcilers found in target application.');
      }

      // If previous selection is no longer valid, select the last registered reconciler
      final containsSelected =
          _reconcilers.any((r) => r['id'] == _selectedReconcilerId);
      if (!containsSelected) {
        _selectedReconcilerId = _reconcilers.last['id'] as String?;
      }

      // 3. Fetch the fiber tree snapshot for the selected reconciler
      await _fetchSelectedTree();
    } catch (e) {
      setState(() {
        _error = 'Error loading inspector data: $e';
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _fetchSelectedTree() async {
    final service = serviceManager.service;
    final isolateId = serviceManager.isolateManager.mainIsolate.value?.id;
    if (service == null || isolateId == null || _selectedReconcilerId == null)
      return;

    final response = await service.callServiceExtension(
      'ext.reactor.inspectTree',
      isolateId: isolateId,
      args: {'reconcilerId': _selectedReconcilerId},
    );

    final data = response.json;
    if (data == null) {
      throw StateError('inspectTree returned empty response.');
    }

    setState(() {
      _treeData = data;
      // Auto-expand root node if expanded list is empty
      final rootId = data['id'] as int?;
      if (rootId != null && _expandedNodeIds.isEmpty) {
        _expandedNodeIds.add(rootId);
      }
    });
  }

  Future<void> _captureComponent(int id) async {
    final service = serviceManager.service;
    final isolateId = serviceManager.isolateManager.mainIsolate.value?.id;

    if (service == null || isolateId == null || _selectedReconcilerId == null)
      return;

    setState(() {
      _capturing = true;
      _captureError = null;
      _capturedImageBytes = null;
    });

    try {
      final response = await service.callServiceExtension(
        'ext.reactor.captureComponent',
        isolateId: isolateId,
        args: {
          'id': id.toString(),
          'reconcilerId': _selectedReconcilerId!,
        },
      );

      final pngBase64 = response.json?['pngBase64'] as String?;
      if (pngBase64 != null) {
        setState(() {
          _capturedImageBytes = base64Decode(pngBase64);
        });
      } else {
        throw StateError('Capture response missing pngBase64 data.');
      }
    } catch (e) {
      setState(() {
        _captureError = 'Screenshot failed: $e';
      });
    } finally {
      setState(() {
        _capturing = false;
      });
    }
  }

  void _expandAll(Map<String, dynamic>? node) {
    if (node == null) return;
    final id = node['id'] as int?;
    if (id != null) {
      setState(() {
        _expandedNodeIds.add(id);
      });
    }
    final children = node['children'] as List<dynamic>?;
    if (children != null) {
      for (final child in children) {
        _expandAll(child as Map<String, dynamic>);
      }
    }
    final next = node['next'] as Map<String, dynamic>?;
    if (next != null) {
      _expandAll(next);
    }
  }

  void _collapseAll() {
    setState(() {
      _expandedNodeIds.clear();
      if (_treeData != null) {
        final rootId = _treeData!['id'] as int?;
        if (rootId != null) {
          _expandedNodeIds.add(rootId);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.bolt, color: Colors.amber),
            const SizedBox(width: 8),
            const Text('Reactor Inspector'),
          ],
        ),
        actions: [
          // Reconciler Dropdown Selector
          if (_reconcilers.isNotEmpty) ...[
            const Center(child: Text('Active View:  ')),
            Center(
              child: DropdownButton<String>(
                value: _selectedReconcilerId,
                dropdownColor: theme.cardColor,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
                underline: Container(
                  height: 2,
                  color: theme.colorScheme.primary,
                ),
                items: _reconcilers.map((r) {
                  return DropdownMenuItem<String>(
                    value: r['id'] as String,
                    child: Text(r['name'] as String? ?? 'Reconciler'),
                  );
                }).toList(),
                onChanged: (val) async {
                  if (val != null && val != _selectedReconcilerId) {
                    setState(() {
                      _selectedReconcilerId = val;
                      _selectedNode = null;
                      _capturedImageBytes = null;
                      _captureError = null;
                      _loading = true;
                    });
                    try {
                      await _fetchSelectedTree();
                    } catch (e) {
                      setState(() {
                        _error = 'Error changing reconciler tree: $e';
                      });
                    } finally {
                      setState(() {
                        _loading = false;
                      });
                    }
                  }
                },
              ),
            ),
            const SizedBox(width: 16),
          ],
          IconButton(
            icon: const Icon(Icons.unfold_more),
            tooltip: 'Expand All',
            onPressed: () => _expandAll(_treeData),
          ),
          IconButton(
            icon: const Icon(Icons.unfold_less),
            tooltip: 'Collapse All',
            onPressed: _collapseAll,
          ),
          const SizedBox(width: 8),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh Tree',
              onPressed: _refresh,
            ),
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 48, color: Colors.red),
                    const SizedBox(height: 16),
                    Text(_error!, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _refresh,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : _treeData == null
              ? const Center(child: Text('No Reactor tree loaded.'))
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Left Pane: Tree View
                    Expanded(
                      flex: 4,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            right: BorderSide(color: theme.dividerColor),
                          ),
                        ),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(12),
                          child: _buildNode(_treeData!),
                        ),
                      ),
                    ),
                    // Right Pane: Details View
                    Expanded(
                      flex: 5,
                      child: _selectedNode == null
                          ? const Center(
                              child: Text(
                                'Select a fiber node in the tree to inspect details.',
                                style: TextStyle(fontStyle: FontStyle.italic),
                              ),
                            )
                          : _NodeDetailsView(
                              node: _selectedNode!,
                              isCaptureAvailable: _isCaptureAvailable,
                              capturing: _capturing,
                              capturedImageBytes: _capturedImageBytes,
                              captureError: _captureError,
                              onCapturePressed: () => _captureComponent(
                                _selectedNode!['id'] as int,
                              ),
                            ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildNode(Map<String, dynamic> node) {
    final theme = Theme.of(context);
    final id = node['id'] as int;
    final component = node['component'] as Map<String, dynamic>;
    final type = component['type'] as String;
    final key = component['key'] as String;
    final isDirty = node['isDirty'] as bool? ?? false;
    final children = node['children'] as List<dynamic>? ?? [];
    final next = node['next'] as Map<String, dynamic>?;

    final hasSubtree = children.isNotEmpty || next != null;
    final isExpanded = _expandedNodeIds.contains(id);
    final isSelected = _selectedNode != null && _selectedNode!['id'] == id;

    Widget row = InkWell(
      onTap: () {
        setState(() {
          _selectedNode = node;
          _capturedImageBytes = null;
          _captureError = null;
        });
      },
      child: Container(
        color: isSelected ? theme.colorScheme.primaryContainer : null,
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: Row(
          children: [
            if (hasSubtree)
              IconButton(
                icon: Icon(
                  isExpanded ? Icons.arrow_drop_down : Icons.arrow_right,
                  color: isSelected
                      ? theme.colorScheme.onPrimaryContainer
                      : theme.colorScheme.onSurface,
                ),
                iconSize: 18,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  setState(() {
                    if (isExpanded) {
                      _expandedNodeIds.remove(id);
                    } else {
                      _expandedNodeIds.add(id);
                    }
                  });
                },
              )
            else
              const SizedBox(width: 18),
            const SizedBox(width: 4),
            Text(
              type,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontFamily: 'monospace',
                fontSize: 13,
                color: isSelected
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurface,
              ),
            ),
            Text(
              ' #$id',
              style: TextStyle(
                color: isSelected
                    ? theme.colorScheme.onPrimaryContainer.withOpacity(0.7)
                    : theme.colorScheme.onSurface.withOpacity(0.6),
                fontSize: 11,
                fontFamily: 'monospace',
              ),
            ),
            if (key != 'null' && key.isNotEmpty)
              Text(
                ' (key: $key)',
                style: TextStyle(
                  color: Colors.blue.shade700,
                  fontSize: 11,
                  fontFamily: 'monospace',
                ),
              ),
            if (isDirty)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row,
        if (isExpanded && hasSubtree)
          Padding(
            padding: const EdgeInsets.only(left: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...children.map((c) => _buildNode(c as Map<String, dynamic>)),
                if (next != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0, top: 4.0),
                        child: Row(
                          children: [
                            Icon(Icons.subdirectory_arrow_right,
                                size: 12, color: theme.disabledColor),
                            const SizedBox(width: 4),
                            Text(
                              'Continuation (Resume)',
                              style: TextStyle(
                                color: theme.disabledColor,
                                fontSize: 10,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _buildNode(next),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _NodeDetailsView extends StatelessWidget {
  final Map<String, dynamic> node;
  final bool isCaptureAvailable;
  final bool capturing;
  final Uint8List? capturedImageBytes;
  final String? captureError;
  final VoidCallback onCapturePressed;

  const _NodeDetailsView({
    required this.node,
    required this.isCaptureAvailable,
    required this.capturing,
    this.capturedImageBytes,
    this.captureError,
    required this.onCapturePressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final component = node['component'] as Map<String, dynamic>;
    final type = component['type'] as String;
    final propsStr = component['props'] as String?;

    final hooksStr = node['hooks'] as String?;
    final contextStr = node['context'] as String?;
    final yeetsStr = node['yeets'] as String?;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    type,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                    ),
                  ),
                  Text(
                    'Fiber ID #${node['id']} | Depth ${node['depth']}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.hintColor,
                    ),
                  ),
                ],
              ),
            ),
            if (isCaptureAvailable)
              ElevatedButton.icon(
                onPressed: capturing ? null : onCapturePressed,
                icon: capturing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.camera_alt),
                label: const Text('Capture Snapshot'),
              ),
          ],
        ),
        const Divider(height: 24),

        // Visual screenshot preview (if captured)
        if (capturedImageBytes != null) ...[
          _SectionHeader(title: 'Visual Representation'),
          const SizedBox(height: 8),
          Center(
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: theme.dividerColor),
                borderRadius: BorderRadius.circular(4),
              ),
              padding: const EdgeInsets.all(8),
              child: Image.memory(
                capturedImageBytes!,
                fit: BoxFit.contain,
                height: 180,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ] else if (captureError != null) ...[
          _SectionHeader(title: 'Visual Representation'),
          const SizedBox(height: 8),
          Text(captureError!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 16),
        ],

        // Properties / Props Section
        _SectionHeader(title: 'Properties & Props'),
        const SizedBox(height: 8),
        _buildComponentPropsTable(component, propsStr, theme),
        const SizedBox(height: 16),

        // Hooks Section
        _SectionHeader(title: 'Hooks'),
        const SizedBox(height: 8),
        _buildHooksView(hooksStr, theme),
        const SizedBox(height: 16),

        // Context Values Section
        _SectionHeader(title: 'Context'),
        const SizedBox(height: 8),
        _buildContextView(contextStr, theme),
        const SizedBox(height: 16),

        // Spatial Reduction (Yeets) Section
        _SectionHeader(title: 'Spatial Reduction (Yeets)'),
        const SizedBox(height: 8),
        _buildYeetsView(yeetsStr, theme),
      ],
    );
  }

  Widget _buildComponentPropsTable(
      Map<String, dynamic> component, String? propsStr, ThemeData theme) {
    final properties = <String, String>{};
    component.forEach((k, v) {
      if (k != 'type' && k != 'props') {
        properties[k] = v.toString();
      }
    });

    if (propsStr != null && propsStr.isNotEmpty) {
      properties['props'] = propsStr;
    }

    if (properties.isEmpty) {
      return const Text('No properties defined.',
          style: TextStyle(fontStyle: FontStyle.italic));
    }

    return Table(
      border: TableBorder.all(color: theme.dividerColor, width: 0.5),
      columnWidths: const {
        0: FlexColumnWidth(1),
        1: FlexColumnWidth(2),
      },
      children: properties.entries.map((e) {
        return TableRow(
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: SelectableText(
                e.key,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: SelectableText(
                e.value,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                ),
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildHooksView(String? hooksStr, ThemeData theme) {
    if (hooksStr == null || hooksStr.isEmpty || hooksStr == '[]') {
      return const Text('No active hooks.',
          style: TextStyle(fontStyle: FontStyle.italic));
    }

    try {
      final List<dynamic> hooks = jsonDecode(hooksStr);
      if (hooks.isEmpty) {
        return const Text('No active hooks.',
            style: TextStyle(fontStyle: FontStyle.italic));
      }

      return Table(
        border: TableBorder.all(color: theme.dividerColor, width: 0.5),
        columnWidths: const {
          0: FlexColumnWidth(1),
          1: FlexColumnWidth(2),
        },
        children: hooks.asMap().entries.map((entry) {
          final index = entry.key;
          final hook = entry.value as Map<String, dynamic>;
          final type = hook['type'] ?? 'hook';
          final value = hook['value'] ?? 'null';

          return TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: SelectableText(
                  '$type #$index',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: SelectableText(
                  value.toString(),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      );
    } catch (e) {
      return SelectableText('Error parsing hooks: $e\nRaw: $hooksStr');
    }
  }

  Widget _buildContextView(String? contextStr, ThemeData theme) {
    if (contextStr == null || contextStr.isEmpty || contextStr == '{}') {
      return const Text('No context values.',
          style: TextStyle(fontStyle: FontStyle.italic));
    }

    try {
      final Map<String, dynamic> contextMap = jsonDecode(contextStr);
      if (contextMap.isEmpty) {
        return const Text('No context values.',
            style: TextStyle(fontStyle: FontStyle.italic));
      }

      return Table(
        border: TableBorder.all(color: theme.dividerColor, width: 0.5),
        columnWidths: const {
          0: FlexColumnWidth(1),
          1: FlexColumnWidth(2),
        },
        children: contextMap.entries.map((e) {
          return TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: SelectableText(
                  e.key,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: SelectableText(
                  e.value.toString(),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      );
    } catch (e) {
      return SelectableText('Error parsing context: $e\nRaw: $contextStr');
    }
  }

  Widget _buildYeetsView(String? yeetsStr, ThemeData theme) {
    if (yeetsStr == null || yeetsStr.isEmpty || yeetsStr == 'null') {
      return const Text('Not inside a spatial reduction (Yeet) scope.',
          style: TextStyle(fontStyle: FontStyle.italic));
    }

    try {
      final Map<String, dynamic> yeetsMap = jsonDecode(yeetsStr);
      return Table(
        border: TableBorder.all(color: theme.dividerColor, width: 0.5),
        columnWidths: const {
          0: FlexColumnWidth(1),
          1: FlexColumnWidth(2),
        },
        children: yeetsMap.entries.map((e) {
          return TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: SelectableText(
                  e.key,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: SelectableText(
                  e.value.toString(),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      );
    } catch (e) {
      return SelectableText('Error parsing yeets: $e\nRaw: $yeetsStr');
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12.0, bottom: 4.0),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
