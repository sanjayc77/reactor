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

  /// Minimum lines to display.
  final int? minLines;

  /// Maximum lines to display.
  final int? maxLines;

  /// Called when user submits single line (e.g. Enter key).
  final void Function(String)? onSubmitted;

  /// Whether this text edit supports multiline editing.
  bool get isMultiline => maxLines == null || maxLines! > 1;

  const TextEdit({
    super.key,
    this.value,
    this.initialText = '',
    this.onChanged,
    this.onSubmitted,
    this.style,
    this.focusNode,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    this.autofocus = false,
    this.minLines = 1,
    this.maxLines = 1,
  });

  @override
  get props => (
    value,
    initialText,
    style,
    focusNode,
    padding,
    autofocus,
    minLines,
    maxLines,
  );

  @override
  Iterable<Component>? render() {
    // 1. Resolve controlled vs uncontrolled state
    final (localState, setLocalState) = useState(
      EditorStateSnapshot(
        text: initialText,
        selectionBase: 0,
        selectionExtent: 0,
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
        keyboardClient.attach(
          state,
          configuration: TextInputConfiguration(
            inputType: isMultiline
                ? TextInputType.multiline
                : TextInputType.text,
            inputAction: isMultiline
                ? TextInputAction.newline
                : TextInputAction.done,
            enableDeltaModel: true,
          ),
        );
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
    }, [isFocused, focusManager, isMultiline]);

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
    }, [state.text, style, defaultStyle, theme, paragraphWidth, maxLines]);

    // 6. Height & Layout Calculations
    final lineMetrics = paragraph.computeLineMetrics();
    final double singleLineHeight = lineMetrics.isNotEmpty
        ? lineMetrics.first.height
        : (style?.fontSize ?? 16.0) * (style?.height ?? 1.2);
    final double minH = (minLines ?? 1) * singleLineHeight;
    final double maxH = maxLines != null
        ? maxLines! * singleLineHeight
        : double.infinity;
    final double layoutHeight = paragraph.height.clamp(minH, maxH);

    // 7. Caret Rect & Scroll Offset Calculation (synchronous auto-scroll)
    final (scrollOffsetState, setScrollOffsetState) = useState<ui.Offset>(
      ui.Offset.zero,
    );
    final scrollOffsetRef = useRef<ui.Offset>(scrollOffsetState);
    final stickyXColumnRef = useRef<double?>(null);

    final paragraphRef = useRef<ui.Paragraph>(paragraph);
    paragraphRef.value = paragraph;
    final layoutHeightRef = useRef<double>(layoutHeight);
    layoutHeightRef.value = layoutHeight;
    final singleLineHeightRef = useRef<double>(singleLineHeight);
    singleLineHeightRef.value = singleLineHeight;

    ui.Rect getCaretRectFor(EditorStateSnapshot st, ui.Paragraph p) {
      if (st.text.isEmpty) {
        return ui.Rect.fromLTWH(0.0, 0.0, 0.0, p.height);
      }
      final offset = st.selectionExtent;
      final metrics = p.computeLineMetrics();
      if (offset >= st.text.length) {
        if (st.text.endsWith('\n')) {
          if (metrics.isNotEmpty) {
            final lastLine = metrics.last;
            final top = lastLine.baseline - lastLine.ascent;
            final height = lastLine.height;
            return ui.Rect.fromLTWH(0.0, top, 0.0, height);
          }
        }
        final boxes = p.getBoxesForRange(
          st.text.length - 1,
          st.text.length,
          boxHeightStyle: ui.BoxHeightStyle.tight,
          boxWidthStyle: ui.BoxWidthStyle.tight,
        );
        if (boxes.isNotEmpty) {
          final box = boxes.first;
          return ui.Rect.fromLTRB(box.right, box.top, box.right, box.bottom);
        }
      } else {
        final boxes = p.getBoxesForRange(
          offset,
          offset + 1,
          boxHeightStyle: ui.BoxHeightStyle.tight,
          boxWidthStyle: ui.BoxWidthStyle.tight,
        );
        if (boxes.isNotEmpty) {
          final box = boxes.first;
          return ui.Rect.fromLTRB(box.left, box.top, box.left, box.bottom);
        }
      }
      return ui.Rect.fromLTWH(0.0, 0.0, 0.0, p.height);
    }

    ui.Rect getCaretRect() => getCaretRectFor(state, paragraph);

    int getCurrentLineIndex(ui.Rect caret, List<ui.LineMetrics> metrics) {
      if (metrics.isEmpty) return 0;
      final centerY = caret.top + (caret.height / 2.0);
      for (int i = 0; i < metrics.length; i++) {
        final lm = metrics[i];
        final lTop = lm.baseline - lm.ascent;
        final lBottom = lTop + lm.height;
        if (centerY >= lTop && centerY <= lBottom) {
          return i;
        }
      }
      return centerY < (metrics.first.baseline - metrics.first.ascent)
          ? 0
          : metrics.length - 1;
    }

    (int, int) getLineBounds(int lineIndex, String text) {
      if (text.isEmpty) return (0, 0);
      int currentLine = 0;
      int start = 0;
      for (int i = 0; i < text.length; i++) {
        if (currentLine == lineIndex) {
          int end = text.indexOf('\n', start);
          if (end == -1) end = text.length;
          return (start, end);
        }
        if (text[i] == '\n') {
          currentLine++;
          start = i + 1;
        }
      }
      if (currentLine == lineIndex) {
        return (start, text.length);
      }
      return (0, text.length);
    }

    int getVerticalTargetIndex(int deltaLines) {
      final p = paragraphRef.value;
      final metrics = p.computeLineMetrics();
      if (metrics.isEmpty) return 0;

      final currentState = latestStateRef.value;
      final caret = getCaretRectFor(currentState, p);
      final targetX = stickyXColumnRef.value ?? caret.left;
      stickyXColumnRef.value = targetX;

      final curLineIdx = getCurrentLineIndex(caret, metrics);
      final targetLineIdx = (curLineIdx + deltaLines).clamp(
        0,
        metrics.length - 1,
      );

      if (targetLineIdx == 0 && curLineIdx == 0 && deltaLines < 0) {
        return 0;
      }
      if (targetLineIdx == metrics.length - 1 &&
          curLineIdx == metrics.length - 1 &&
          deltaLines > 0) {
        return currentState.text.length;
      }

      final targetLine = metrics[targetLineIdx];
      final targetY =
          (targetLine.baseline - targetLine.ascent) + (targetLine.height / 2.0);
      final rawIdx = p.getPositionForOffset(ui.Offset(targetX, targetY)).offset;
      final (lStart, lEnd) = getLineBounds(targetLineIdx, currentState.text);
      return rawIdx.clamp(lStart, lEnd);
    }

    final lastStateRef = useRef<EditorStateSnapshot?>(null);
    final bool selectionChanged =
        lastStateRef.value == null ||
        lastStateRef.value!.text != state.text ||
        lastStateRef.value!.selectionBase != state.selectionBase ||
        lastStateRef.value!.selectionExtent != state.selectionExtent;
    lastStateRef.value = state;

    final caretRect = getCaretRect();
    final double viewportWidth = paragraphWidth;
    final double viewportHeight = layoutHeight;

    double nextScrollX = scrollOffsetRef.value.dx;
    double nextScrollY = scrollOffsetRef.value.dy;

    final double maxScrollX = (paragraph.longestLine - viewportWidth).clamp(
      0.0,
      double.infinity,
    );
    final double maxScrollY = (paragraph.height - viewportHeight).clamp(
      0.0,
      double.infinity,
    );

    if (selectionChanged) {
      final double caretX = caretRect.left;
      if (caretX < nextScrollX) {
        nextScrollX = caretX;
      } else if (caretX > nextScrollX + viewportWidth - 20) {
        nextScrollX = caretX - viewportWidth + 20;
      }

      final double caretTop = caretRect.top;
      final double caretBottom = caretRect.bottom;
      if (caretTop < nextScrollY) {
        nextScrollY = caretTop;
      } else if (caretBottom > nextScrollY + viewportHeight) {
        nextScrollY = caretBottom - viewportHeight;
      }
    }

    nextScrollX = nextScrollX.clamp(0.0, maxScrollX);
    nextScrollY = nextScrollY.clamp(0.0, maxScrollY);

    scrollOffsetRef.value = ui.Offset(nextScrollX, nextScrollY);

    // 7. Physical Keyboard Events (Arrow left/right, backspace, delete, home, end)
    useEffect(() {
      node.onKeyEvent = (keyData) {
        if (keyData.type != ui.KeyEventType.down &&
            keyData.type != ui.KeyEventType.repeat) {
          return false;
        }

        final currentState = latestStateRef.value;
        final currentUpdateState = updateStateRef.value;

        final isShift =
            focusManager?.isShiftPressed ??
            HardwareKeyboard.instance.isShiftPressed;
        final isMetaOrControl =
            focusManager?.isMetaOrControlPressed ??
            (HardwareKeyboard.instance.isMetaPressed ||
                HardwareKeyboard.instance.isControlPressed);
        final isWordModifier =
            focusManager?.isWordModifierPressed ??
            (HardwareKeyboard.instance.isAltPressed ||
                HardwareKeyboard.instance.isControlPressed);

        final keyId = keyData.logical;

        final isVerticalKey =
            keyId == LogicalKeyboardKey.arrowUp.keyId ||
            keyId == LogicalKeyboardKey.arrowDown.keyId ||
            keyId == LogicalKeyboardKey.pageUp.keyId ||
            keyId == LogicalKeyboardKey.pageDown.keyId;
        if (!isVerticalKey) {
          stickyXColumnRef.value = null;
        }

        // Cmd+A / Ctrl+A: Select All
        if (isMetaOrControl && keyId == LogicalKeyboardKey.keyA.keyId) {
          currentUpdateState(
            currentState.copyWith(
              selectionBase: 0,
              selectionExtent: currentState.text.length,
            ),
          );
          return true;
        }

        // Cmd+C / Ctrl+C: Copy
        if (isMetaOrControl && keyId == LogicalKeyboardKey.keyC.keyId) {
          if (!currentState.isCollapsed) {
            final selectedText = currentState.text.substring(
              currentState.selectionStart,
              currentState.selectionEnd,
            );
            Clipboard.setData(ClipboardData(text: selectedText));
          }
          return true;
        }

        // Cmd+X / Ctrl+X: Cut
        if (isMetaOrControl && keyId == LogicalKeyboardKey.keyX.keyId) {
          if (!currentState.isCollapsed) {
            final selectedText = currentState.text.substring(
              currentState.selectionStart,
              currentState.selectionEnd,
            );
            Clipboard.setData(ClipboardData(text: selectedText));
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
          }
          return true;
        }

        // Cmd+V / Ctrl+V: Paste
        if (isMetaOrControl && keyId == LogicalKeyboardKey.keyV.keyId) {
          Clipboard.getData('text/plain').then((data) {
            final textToPaste = data?.text;
            if (textToPaste != null && textToPaste.isNotEmpty) {
              final latestState = latestStateRef.value;
              final update = updateStateRef.value;
              if (!latestState.isCollapsed) {
                update(
                  applyMutation(
                    latestState,
                    ReplaceRange(
                      textToPaste,
                      latestState.selectionStart,
                      latestState.selectionEnd,
                      selectionBase:
                          latestState.selectionStart + textToPaste.length,
                      selectionExtent:
                          latestState.selectionStart + textToPaste.length,
                      composingStart: -1,
                      composingEnd: -1,
                    ),
                  ),
                );
              } else {
                update(
                  applyMutation(
                    latestState,
                    InsertText(
                      textToPaste,
                      latestState.selectionExtent,
                      selectionBase:
                          latestState.selectionExtent + textToPaste.length,
                      selectionExtent:
                          latestState.selectionExtent + textToPaste.length,
                      composingStart: -1,
                      composingEnd: -1,
                    ),
                  ),
                );
              }
            }
          });
          return true;
        }

        // Arrow Left
        if (keyId == LogicalKeyboardKey.arrowLeft.keyId) {
          if (isWordModifier) {
            int getWordLeft(int extent) {
              if (extent <= 0) return 0;
              int i = extent - 1;
              while (i > 0 && !RegExp(r'\w').hasMatch(currentState.text[i])) {
                i--;
              }
              final range = paragraphRef.value.getWordBoundary(
                ui.TextPosition(offset: i),
              );
              return range.start;
            }

            final targetIdx = getWordLeft(currentState.selectionExtent);
            if (isShift) {
              currentUpdateState(
                currentState.copyWith(selectionExtent: targetIdx),
              );
            } else {
              currentUpdateState(
                currentState.copyWith(
                  selectionBase: targetIdx,
                  selectionExtent: targetIdx,
                ),
              );
            }
          } else if (isShift) {
            final nextIdx = (currentState.selectionExtent - 1).clamp(
              0,
              currentState.text.length,
            );
            currentUpdateState(currentState.copyWith(selectionExtent: nextIdx));
          } else if (!currentState.isCollapsed) {
            final idx = currentState.selectionStart;
            currentUpdateState(
              currentState.copyWith(selectionBase: idx, selectionExtent: idx),
            );
          } else {
            final nextIdx = (currentState.selectionExtent - 1).clamp(
              0,
              currentState.text.length,
            );
            currentUpdateState(
              currentState.copyWith(
                selectionBase: nextIdx,
                selectionExtent: nextIdx,
              ),
            );
          }
          return true;
        } else if (keyId == LogicalKeyboardKey.arrowRight.keyId) {
          if (isWordModifier) {
            int getWordRight(int extent) {
              if (extent >= currentState.text.length) {
                return currentState.text.length;
              }
              int i = extent;
              while (i < currentState.text.length &&
                  !RegExp(r'\w').hasMatch(currentState.text[i])) {
                i++;
              }
              if (i >= currentState.text.length) {
                return currentState.text.length;
              }
              final range = paragraphRef.value.getWordBoundary(
                ui.TextPosition(offset: i),
              );
              return range.end;
            }

            final targetIdx = getWordRight(currentState.selectionExtent);
            if (isShift) {
              currentUpdateState(
                currentState.copyWith(selectionExtent: targetIdx),
              );
            } else {
              currentUpdateState(
                currentState.copyWith(
                  selectionBase: targetIdx,
                  selectionExtent: targetIdx,
                ),
              );
            }
          } else if (isShift) {
            final nextIdx = (currentState.selectionExtent + 1).clamp(
              0,
              currentState.text.length,
            );
            currentUpdateState(currentState.copyWith(selectionExtent: nextIdx));
          } else if (!currentState.isCollapsed) {
            final idx = currentState.selectionEnd;
            currentUpdateState(
              currentState.copyWith(selectionBase: idx, selectionExtent: idx),
            );
          } else {
            final nextIdx = (currentState.selectionExtent + 1).clamp(
              0,
              currentState.text.length,
            );
            currentUpdateState(
              currentState.copyWith(
                selectionBase: nextIdx,
                selectionExtent: nextIdx,
              ),
            );
          }
          return true;
        } else if (keyId == LogicalKeyboardKey.arrowUp.keyId) {
          if (!isMultiline) {
            currentUpdateState(
              isShift
                  ? currentState.copyWith(selectionExtent: 0)
                  : currentState.copyWith(selectionBase: 0, selectionExtent: 0),
            );
            return true;
          } else {
            final targetIdx = getVerticalTargetIndex(-1);
            currentUpdateState(
              isShift
                  ? currentState.copyWith(selectionExtent: targetIdx)
                  : currentState.copyWith(
                      selectionBase: targetIdx,
                      selectionExtent: targetIdx,
                    ),
            );
            return true;
          }
        } else if (keyId == LogicalKeyboardKey.arrowDown.keyId) {
          if (!isMultiline) {
            final maxLen = currentState.text.length;
            currentUpdateState(
              isShift
                  ? currentState.copyWith(selectionExtent: maxLen)
                  : currentState.copyWith(
                      selectionBase: maxLen,
                      selectionExtent: maxLen,
                    ),
            );
            return true;
          } else {
            final targetIdx = getVerticalTargetIndex(1);
            currentUpdateState(
              isShift
                  ? currentState.copyWith(selectionExtent: targetIdx)
                  : currentState.copyWith(
                      selectionBase: targetIdx,
                      selectionExtent: targetIdx,
                    ),
            );
            return true;
          }
        } else if (keyId == LogicalKeyboardKey.pageUp.keyId) {
          final visibleLines =
              (layoutHeightRef.value / singleLineHeightRef.value).round().clamp(
                1,
                100,
              );
          final targetIdx = getVerticalTargetIndex(-visibleLines);
          currentUpdateState(
            isShift
                ? currentState.copyWith(selectionExtent: targetIdx)
                : currentState.copyWith(
                    selectionBase: targetIdx,
                    selectionExtent: targetIdx,
                  ),
          );
          return true;
        } else if (keyId == LogicalKeyboardKey.pageDown.keyId) {
          final visibleLines =
              (layoutHeightRef.value / singleLineHeightRef.value).round().clamp(
                1,
                100,
              );
          final targetIdx = getVerticalTargetIndex(visibleLines);
          currentUpdateState(
            isShift
                ? currentState.copyWith(selectionExtent: targetIdx)
                : currentState.copyWith(
                    selectionBase: targetIdx,
                    selectionExtent: targetIdx,
                  ),
          );
          return true;
        } else if (keyId == LogicalKeyboardKey.home.keyId) {
          if (isShift) {
            currentUpdateState(currentState.copyWith(selectionExtent: 0));
          } else {
            currentUpdateState(
              currentState.copyWith(selectionBase: 0, selectionExtent: 0),
            );
          }
          return true;
        } else if (keyId == LogicalKeyboardKey.end.keyId) {
          if (isShift) {
            currentUpdateState(
              currentState.copyWith(selectionExtent: currentState.text.length),
            );
          } else {
            currentUpdateState(
              currentState.copyWith(
                selectionBase: currentState.text.length,
                selectionExtent: currentState.text.length,
              ),
            );
          }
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
          } else if (currentState.selectionExtent > 0) {
            final idx = currentState.selectionExtent - 1;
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
          } else if (currentState.selectionExtent < currentState.text.length) {
            final idx = currentState.selectionExtent;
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
        } else if (keyId == LogicalKeyboardKey.enter.keyId ||
            keyId == LogicalKeyboardKey.numpadEnter.keyId) {
          if (isMultiline) {
            final start = currentState.selectionStart;
            final end = currentState.selectionEnd;
            final nextState = applyMutation(
              currentState,
              ReplaceRange(
                '\n',
                start,
                end,
                selectionBase: start + 1,
                selectionExtent: start + 1,
                composingStart: -1,
                composingEnd: -1,
              ),
            );
            currentUpdateState(nextState);
          } else {
            onSubmitted?.call(currentState.text);
          }
          return true;
        }
        return false;
      };
      return () => node.onKeyEvent = null;
    }, [node, isMultiline, onSubmitted]);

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
        scrollOffset: scrollOffsetRef.value,
        caretRect: caretRect,
      ),
      delegate: FixedSizeLayoutDelegate(ui.Size(paragraphWidth, layoutHeight)),
    );

    return GestureDetector(
      touchSlop: 2.0,
      onTapDown: (event) {
        stickyXColumnRef.value = null;
        focusManager?.requestFocus(node);
        final localOffset =
            event.localPosition -
            ui.Offset(padding.left, padding.top) +
            scrollOffsetRef.value;
        final position = paragraph.getPositionForOffset(localOffset);
        updateState(
          latestStateRef.value.copyWith(
            selectionBase: position.offset,
            selectionExtent: position.offset,
          ),
        );
      },
      onDoubleTap: (event) {
        stickyXColumnRef.value = null;
        focusManager?.requestFocus(node);
        final localOffset =
            event.localPosition -
            ui.Offset(padding.left, padding.top) +
            scrollOffsetRef.value;
        final position = paragraph.getPositionForOffset(localOffset);
        final text = latestStateRef.value.text;
        int targetPos = position.offset;
        if (targetPos > 0 &&
            targetPos <= text.length &&
            (targetPos == text.length ||
                !RegExp(r'\w').hasMatch(text[targetPos]))) {
          if (RegExp(r'\w').hasMatch(text[targetPos - 1])) {
            targetPos = targetPos - 1;
          }
        }
        final range = paragraph.getWordBoundary(
          ui.TextPosition(offset: targetPos),
        );
        updateState(
          latestStateRef.value.copyWith(
            selectionBase: range.start,
            selectionExtent: range.end,
          ),
        );
      },
      onTripleTap: (event) {
        stickyXColumnRef.value = null;
        focusManager?.requestFocus(node);
        final localOffset =
            event.localPosition -
            ui.Offset(padding.left, padding.top) +
            scrollOffsetRef.value;
        final position = paragraph.getPositionForOffset(localOffset);
        final text = latestStateRef.value.text;

        int pStart = 0;
        int pEnd = text.length;
        if (text.contains('\n')) {
          final lastNl = text.lastIndexOf(
            '\n',
            (position.offset - 1).clamp(0, text.length),
          );
          pStart = lastNl == -1 ? 0 : lastNl + 1;
          final nextNl = text.indexOf(
            '\n',
            position.offset.clamp(0, text.length),
          );
          pEnd = nextNl == -1 ? text.length : nextNl;
        }

        updateState(
          latestStateRef.value.copyWith(
            selectionBase: pStart,
            selectionExtent: pEnd,
          ),
        );
      },
      onPanStart: (event) {
        stickyXColumnRef.value = null;
        focusManager?.requestFocus(node);
        final localOffset =
            event.localPosition -
            ui.Offset(padding.left, padding.top) +
            scrollOffsetRef.value;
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
      onPointerScroll: (event) {
        final double maxScrollX = (paragraph.longestLine - paragraphWidth)
            .clamp(0.0, double.infinity);
        final double maxScrollY = (paragraph.height - layoutHeight).clamp(
          0.0,
          double.infinity,
        );

        final cur = scrollOffsetRef.value;
        final nextX = (cur.dx + event.scrollDelta.dx).clamp(0.0, maxScrollX);
        final nextY = (cur.dy + event.scrollDelta.dy).clamp(0.0, maxScrollY);

        if (cur.dx != nextX || cur.dy != nextY) {
          final nextOffset = ui.Offset(nextX, nextY);
          scrollOffsetRef.value = nextOffset;
          setScrollOffsetState(nextOffset);
        }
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
  final ui.Offset scrollOffset;
  final ui.Rect caretRect;

  const TextEditPainter({
    required this.state,
    required this.paragraph,
    required this.isFocused,
    required this.showCaret,
    required this.selectionColor,
    required this.caretColor,
    required this.caretWidth,
    required this.scrollOffset,
    required this.caretRect,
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
    scrollOffset,
    caretRect,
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

    final paintOffset = offset - scrollOffset;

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
        paintOffset + ui.Offset(caretRect.left, caretRect.top),
        paintOffset + ui.Offset(caretRect.left, caretRect.bottom),
        paint,
      );
    }

    canvas.restore();
  }
}
