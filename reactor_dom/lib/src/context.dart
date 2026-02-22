import 'package:reactor_core/reactor_core.dart';
import 'package:web/web.dart' as web;

// Context to pass the closest parent element down the tree
final domParentContext = createContext<web.Element?>(null);
