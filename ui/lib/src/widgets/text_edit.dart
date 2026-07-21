import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:reactor_ui/reactor_ui.dart';
import '../edit/text_input_client.dart';
import '../edit/caret_blink.dart';

/// An interactive single-line text input component.
class TextEdit extends Component {
  /// If provided, the widget is in **controlled** mode: it always renders this
  /// state. The parent must update [value] in response to [onChanged] for edits
  /// to appear.
  final EditorStateSnapshot? value;

  /// The initial text for **uncontrolled** mode. Ignored if [value] is
  /// provided.
  final String initialText;

  /// Called whenever the text or selection changes.
  final void Function(EditorStateSnapshot)? onChanged;

  /// The text style for the input. Resolved against theme and defaults if null.
  final TextStyle? style;

  /// An externally-provided [FocusNode]. If null, the widget creates its own.
  final FocusNode? focusNode;

  /// Spacing around the text edit area.
  final EdgeInsets padding;

  /// Whether this text edit should focus itself upon mount.
  final bool autofocus;

  const TextEdit({
    super.key,
    this.value,
    this.initialText = '',
    this.onChanged,
    this.style,
    this.focusNode,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    this.autofocus = false,
  });

  @override
  get props => (value, initialText, style, focusNode, padding, autofocus);

  @override
  Iterable<Component>? render() {
    // 1. Resolve controlled vs uncontrolled state
    final (localState, setLocalState) = useState(
      EditorStateSnapshot(
        text: initialText,
        selectionBase: initialText.length,
        selectionExtent: initialText.length,
      ),
    );

    final state = value ?? localState;

    final latestStateRef = useRef(state);
    if (latestStateRef.value.text != state.text ||
        latestStateRef.value.selectionBase != state.selectionBase ||
        latestStateRef.value.selectionExtent != state.selectionExtent) {
      latestStateRef.value = state;
    }

    void updateState(EditorStateSnapshot nextState) {
      latestStateRef.value = nextState;
      if (value == null) {
        setLocalState(nextState);
      }
      onChanged?.call(nextState);
    }

    final updateStateRef = useRef(updateState);
    updateStateRef.value = updateState;

    // 2. Resolve FocusNode
    final node = useMemo(() => focusNode ?? FocusNode(autofocus: autofocus), [
      focusNode,
    ]);
    final isFocused = useFocus(node, autofocus: autofocus);
    final tappedSet = useContext(tappedContext);
    final myFiber = useFiber();
    final host = useContext(hostContext);
    final focusManager = useContext(focusManagerContext);

    // Tap-outside dismissal using tappedContext
    useEffect(() {
      if (isFocused && tappedSet.isNotEmpty) {
        if (!tappedSet.contains(myFiber.id)) {
          if (focusManager?.focusedNode == node) {
            focusManager?.unfocus();
          }
        }
      }
      return null;
    }, [tappedSet, isFocused, focusManager, node]);

    // 3. Platform IME Connection
    final keyboardClient = useMemo(() {
      return ReactorTextInputClient(
        onMutations: (mutations) {
          final nextState = applyMutations(latestStateRef.value, mutations);
          latestStateRef.value = nextState;
          updateStateRef.value(nextState);
        },
      );
    }, []);

    useEffect(() {
      if (isFocused) {
        keyboardClient.attach(state);
      } else {
        if (focusManager?.focusedNode == null) {
          keyboardClient.detach();
        }
      }
      return () {
        if (focusManager?.focusedNode == null) {
          keyboardClient.detach();
        }
      };
    }, [isFocused, focusManager]);

    useEffect(() {
      if (isFocused && keyboardClient.isAttached) {
        keyboardClient.synchronize(state);
      }
      return null;
    }, [state, isFocused]);

    // 4. Caret Blinking
    final showCaret = useCaretBlink(
      active: isFocused && state.isCollapsed,
      resetToken: state,
    );

    // 5. Build ui.Paragraph
    final theme = useContext(themeContext);
    final defaultStyle = useContext(defaultTextStyleContext);
    final constraints = useContext(constraintsContext);
    final double paragraphWidth =
        (constraints.maxWidth - (padding.left + padding.right)).clamp(
          0.0,
          double.infinity,
        );

    final paragraph = useMemo(() {
      final effectiveStyle = theme.textTheme.bodyMedium
          .merge(defaultStyle)
          .merge(style);
      final resolvedColor = theme.resolve(effectiveStyle.color);

      final pb = ui.ParagraphBuilder(effectiveStyle.toParagraphStyle())
        ..pushStyle(effectiveStyle.toTextStyle(color: resolvedColor))
        ..addText(
          state.text.isEmpty ? ' ' : state.text,
        ); // Non-empty to avoid layout height collapse

      return pb.build()..layout(ui.ParagraphConstraints(width: paragraphWidth));
    }, [state.text, style, defaultStyle, theme, paragraphWidth]);

    // Helper to calculate caret X offset using getBoxesForRange
    double getCaretX() {
      if (state.text.isEmpty) return 0.0;
      final offset = state.selectionBase;
      if (offset >= state.text.length) {
        final boxes = paragraph.getBoxesForRange(
          state.text.length - 1,
          state.text.length,
          boxHeightStyle: ui.BoxHeightStyle.tight,
          boxWidthStyle: ui.BoxWidthStyle.tight,
        );
        if (boxes.isNotEmpty) {
          return boxes.first.right;
        }
      } else {
        final boxes = paragraph.getBoxesForRange(
          offset,
          offset + 1,
          boxHeightStyle: ui.BoxHeightStyle.tight,
          boxWidthStyle: ui.BoxWidthStyle.tight,
        );
        if (boxes.isNotEmpty) {
          return boxes.first.left;
        }
      }
      return 0.0;
    }

    // 6. Scroll Offset Calculation (keeps cursor visible)
    final caretX = useMemo(() {
      if (!state.isCollapsed) return 0.0;
      return getCaretX();
    }, [state.selectionBase, paragraph]);

    final double viewportWidth = paragraphWidth;
    double nextScrollOffset = state.scrollOffset;

    if (caretX < nextScrollOffset) {
      nextScrollOffset = caretX;
    } else if (caretX > nextScrollOffset + viewportWidth - 20) {
      nextScrollOffset = caretX - viewportWidth + 20;
    }
    final maxScroll = paragraph.longestLine - viewportWidth;
    nextScrollOffset = nextScrollOffset.clamp(
      0.0,
      maxScroll < 0 ? 0.0 : maxScroll,
    );

    if (nextScrollOffset != state.scrollOffset) {
      // Correct scrollOffset in state
      host.addPostFrameCallback(() {
        updateState(state.copyWith(scrollOffset: nextScrollOffset));
      });
    }

    // 7. Physical Keyboard Events (Arrow left/right, backspace, delete, home, end)
    useEffect(() {
      node.onKeyEvent = (keyData) {
        if (keyData.type != ui.KeyEventType.down &&
            keyData.type != ui.KeyEventType.repeat) {
          return false;
        }

        final currentState = latestStateRef.value;
        final currentUpdateState = updateStateRef.value;

        final keyId = keyData.logical;
        if (keyId == LogicalKeyboardKey.arrowLeft.keyId) {
          final nextIdx = (currentState.selectionBase - 1).clamp(
            0,
            currentState.text.length,
          );
          currentUpdateState(
            currentState.copyWith(
              selectionBase: nextIdx,
              selectionExtent: nextIdx,
            ),
          );
          return true;
        } else if (keyId == LogicalKeyboardKey.arrowRight.keyId) {
          final nextIdx = (currentState.selectionBase + 1).clamp(
            0,
            currentState.text.length,
          );
          currentUpdateState(
            currentState.copyWith(
              selectionBase: nextIdx,
              selectionExtent: nextIdx,
            ),
          );
          return true;
        } else if (keyId == LogicalKeyboardKey.home.keyId) {
          currentUpdateState(
            currentState.copyWith(selectionBase: 0, selectionExtent: 0),
          );
          return true;
        } else if (keyId == LogicalKeyboardKey.end.keyId) {
          currentUpdateState(
            currentState.copyWith(
              selectionBase: currentState.text.length,
              selectionExtent: currentState.text.length,
            ),
          );
          return true;
        } else if (keyId == LogicalKeyboardKey.backspace.keyId) {
          if (!currentState.isCollapsed) {
            currentUpdateState(
              applyMutation(
                currentState,
                DeleteRange(
                  currentState.selectionStart,
                  currentState.selectionEnd,
                  selectionBase: currentState.selectionStart,
                  selectionExtent: currentState.selectionStart,
                  composingStart: -1,
                  composingEnd: -1,
                ),
              ),
            );
          } else if (currentState.selectionBase > 0) {
            final idx = currentState.selectionBase - 1;
            currentUpdateState(
              applyMutation(
                currentState,
                DeleteRange(
                  idx,
                  idx + 1,
                  selectionBase: idx,
                  selectionExtent: idx,
                  composingStart: -1,
                  composingEnd: -1,
                ),
              ),
            );
          }
          return true;
        } else if (keyId == LogicalKeyboardKey.delete.keyId) {
          if (!currentState.isCollapsed) {
            currentUpdateState(
              applyMutation(
                currentState,
                DeleteRange(
                  currentState.selectionStart,
                  currentState.selectionEnd,
                  selectionBase: currentState.selectionStart,
                  selectionExtent: currentState.selectionStart,
                  composingStart: -1,
                  composingEnd: -1,
                ),
              ),
            );
          } else if (currentState.selectionBase < currentState.text.length) {
            final idx = currentState.selectionBase;
            currentUpdateState(
              applyMutation(
                currentState,
                DeleteRange(
                  idx,
                  idx + 1,
                  selectionBase: idx,
                  selectionExtent: idx,
                  composingStart: -1,
                  composingEnd: -1,
                ),
              ),
            );
          }
          return true;
        }
        return false;
      };
      return () => node.onKeyEvent = null;
    }, [node]);

    // Gestures and Drag selection
    final dragStartRef = useRef<ui.Offset?>(null);

    final textRender = Render(
      painter: TextEditPainter(
        state: state,
        paragraph: paragraph,
        isFocused: isFocused,
        showCaret: showCaret,
        selectionColor: theme.resolve(const ui.Color(0x332196F3)),
        caretColor: theme.resolve(const ui.Color(0xFF000000)),
        caretWidth: 2.0,
        caretX: getCaretX(),
      ),
      delegate: FixedSizeLayoutDelegate(
        ui.Size(paragraphWidth, paragraph.height),
      ),
    );

    return GestureDetector(
      touchSlop: 2.0,
      onTapDown: (event) {
        focusManager?.requestFocus(node);
        final localOffset =
            event.localPosition -
            ui.Offset(padding.left, padding.top) +
            ui.Offset(latestStateRef.value.scrollOffset, 0);
        final position = paragraph.getPositionForOffset(localOffset);
        updateState(
          latestStateRef.value.copyWith(
            selectionBase: position.offset,
            selectionExtent: position.offset,
          ),
        );
      },
      onPanStart: (event) {
        focusManager?.requestFocus(node);
        final localOffset =
            event.localPosition -
            ui.Offset(padding.left, padding.top) +
            ui.Offset(latestStateRef.value.scrollOffset, 0);
        dragStartRef.value = localOffset;
        final position = paragraph.getPositionForOffset(localOffset);
        updateState(
          latestStateRef.value.copyWith(
            selectionBase: position.offset,
            selectionExtent: position.offset,
          ),
        );
      },
      onPanUpdate: (delta) {
        if (dragStartRef.value == null) return;
        dragStartRef.value = dragStartRef.value! + delta;
        final position = paragraph.getPositionForOffset(dragStartRef.value!);
        updateState(
          latestStateRef.value.copyWith(selectionExtent: position.offset),
        );
      },
      onPanEnd: () {
        dragStartRef.value = null;
      },
      child: padding == EdgeInsets.zero
          ? textRender
          : Padding(padding: padding, child: textRender),
    );
  }
}

class TextEditPainter extends Painter {
  final EditorStateSnapshot state;
  final ui.Paragraph paragraph;
  final bool isFocused;
  final bool showCaret;
  final ui.Color selectionColor;
  final ui.Color caretColor;
  final double caretWidth;
  final double caretX;

  const TextEditPainter({
    required this.state,
    required this.paragraph,
    required this.isFocused,
    required this.showCaret,
    required this.selectionColor,
    required this.caretColor,
    required this.caretWidth,
    required this.caretX,
  });

  @override
  get props => (
    state,
    paragraph,
    isFocused,
    showCaret,
    selectionColor,
    caretColor,
    caretWidth,
    caretX,
  );

  @override
  void draw(PaintContext ctx, ui.Offset offset, Layout layout) {
    final canvas = ctx.canvas;

    canvas.save();
    final caretOverlap = caretWidth / 2.0;
    canvas.clipRect(
      ui.Rect.fromLTRB(
        offset.dx - caretOverlap,
        offset.dy,
        offset.dx + layout.size.width + caretOverlap,
        offset.dy + layout.size.height,
      ),
    );

    final paintOffset = offset + ui.Offset(-state.scrollOffset, 0);

    // 1. Paint selection highlights
    if (isFocused && !state.isCollapsed) {
      final rects = paragraph.getBoxesForRange(
        state.selectionStart,
        state.selectionEnd,
        boxHeightStyle: ui.BoxHeightStyle.tight,
        boxWidthStyle: ui.BoxWidthStyle.tight,
      );
      final paint = ui.Paint()..color = selectionColor;
      for (final box in rects) {
        final rect = ui.Rect.fromLTRB(box.left, box.top, box.right, box.bottom);
        canvas.drawRect(rect.shift(paintOffset), paint);
      }
    }

    // 2. Paint text
    if (state.text.isNotEmpty) {
      canvas.drawParagraph(paragraph, paintOffset);
    }

    // 3. Paint Caret
    if (state.isCollapsed && showCaret) {
      final paint = ui.Paint()
        ..color = caretColor
        ..strokeWidth = caretWidth;

      canvas.drawLine(
        paintOffset + ui.Offset(caretX, 0.0),
        paintOffset + ui.Offset(caretX, paragraph.height),
        paint,
      );
    }

    canvas.restore();
  }
}
