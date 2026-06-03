/// Represents a participant in the gesture arena.
abstract class GestureArenaMember {
  /// Called when this member wins the arena.
  void acceptGesture(int pointer);

  /// Called when this member is rejected by the arena.
  void rejectGesture(int pointer);
}

/// Manages active gesture arenas for each pointer sequence.
class GestureArenaManager {
  final Map<int, _GestureArenaState> _arenas = {};

  /// Adds a member to the arena for the given pointer.
  void add(int pointer, GestureArenaMember member) {
    final state = _arenas.putIfAbsent(pointer, () => _GestureArenaState());
    state.members.add(member);
  }

  /// Closes the arena registration phase for a pointer.
  /// No more members can join.
  void close(int pointer) {
    final state = _arenas[pointer];
    if (state != null) {
      state.isOpen = false;
      _tryResolve(pointer, state);
    }
  }

  /// A member claims victory.
  /// The arena accepts it and rejects all other members.
  void win(int pointer, GestureArenaMember member) {
    final state = _arenas[pointer];
    if (state == null) return;
    
    // Accept the winner
    member.acceptGesture(pointer);
    
    // Reject all other members
    for (final other in [...state.members]) {
      if (other != member) {
        other.rejectGesture(pointer);
      }
    }
    
    _arenas.remove(pointer);
  }

  /// A member rejects itself (e.g. Tap moving past touch slop).
  void reject(int pointer, GestureArenaMember member) {
    final state = _arenas[pointer];
    if (state == null) return;
    
    state.members.remove(member);
    member.rejectGesture(pointer);
    
    _tryResolve(pointer, state);
  }

  /// Clean up/sweep pointer arena on cancel/up.
  void sweep(int pointer) {
    final state = _arenas[pointer];
    if (state == null) return;
    
    // If no one won, resolve by default (e.g. first member wins)
    if (state.members.isNotEmpty) {
      final defaultWinner = state.members.first;
      win(pointer, defaultWinner);
    } else {
      _arenas.remove(pointer);
    }
  }

  void _tryResolve(int pointer, _GestureArenaState state) {
    if (state.isOpen) return;
    
    // If only one member remains, it automatically wins
    if (state.members.length == 1) {
      final winner = state.members.first;
      win(pointer, winner);
    } else if (state.members.isEmpty) {
      _arenas.remove(pointer);
    }
  }
}

class _GestureArenaState {
  final List<GestureArenaMember> members = [];
  bool isOpen = true;
}
