import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Foundation StudioInputRouterCommon05: exact modifiers, no text-field interception,
/// no key-repeat edits. A focused editor handles its own keys before this ancestor.
String? workspaceShortcut(LogicalKeyboardKey key,{bool control=false,bool shift=false,bool alt=false,bool meta=false}){
  if(meta)control=true;
  if(control&&!alt){
    if(key==LogicalKeyboardKey.keyZ)return shift?'redo':'undo';
    if(shift)return null;
    return {LogicalKeyboardKey.keyY:'redo',LogicalKeyboardKey.keyC:'copy',LogicalKeyboardKey.keyX:'cut',LogicalKeyboardKey.keyV:'paste',LogicalKeyboardKey.keyO:'open',LogicalKeyboardKey.keyS:'save',LogicalKeyboardKey.keyN:'new',LogicalKeyboardKey.home:'start',LogicalKeyboardKey.end:'end',LogicalKeyboardKey.digit0:'previewFit'}[key];
  }
  if(shift&&!control&&!alt&&!meta&&key==LogicalKeyboardKey.keyD)return 'duplicate';
  if(control||shift||meta)return null;
  if(alt)return {LogicalKeyboardKey.arrowLeft:'moveLeft',LogicalKeyboardKey.arrowRight:'moveRight'}[key];
  return {LogicalKeyboardKey.space:'play',LogicalKeyboardKey.arrowLeft:'left',LogicalKeyboardKey.arrowRight:'right',LogicalKeyboardKey.escape:'cancel',LogicalKeyboardKey.delete:'delete',LogicalKeyboardKey.f2:'rename'}[key];
}
bool shortcutInputFocused(){
  final primary=FocusManager.instance.primaryFocus;
  if(primary==null)return false;
  bool guarded(Widget w)=>w is EditableText||w is TextField||w is TextFormField||w is SearchBar||w is Slider||w is ButtonStyleButton||w is IconButton||w is DropdownButton||w is PopupMenuButton;
  // FocusNode.context can belong to an internal Focus widget, not TextField.
  // Check both hierarchies; don't intercept composing text or platform IME keys.
  for(final node in [primary,...primary.ancestors]){
    final c=node.context;if(c==null||!c.mounted)continue;
    if(guarded(c.widget)||c.findAncestorStateOfType<EditableTextState>()!=null)return true;
    var blocked=false;c.visitAncestorElements((e){if(guarded(e.widget)){blocked=true;return false;}return true;});
    if(blocked)return true;
  }
  return false;
}
bool shortcutEventReservedForInput(KeyEvent event)=>shortcutInputFocused()||event.character?.runes.any((r)=>r>127)==true;

String? shortcutFromEvent(KeyEvent event){final k=HardwareKeyboard.instance;return workspaceShortcut(event.logicalKey,control:k.isControlPressed,shift:k.isShiftPressed,alt:k.isAltPressed,meta:k.isMetaPressed);}

/// Plain Space is a transport shortcut only outside text, sliders and controls
/// with their own keyboard action (including an accessibility-focused Play).
KeyEventResult handleWorkspaceTransport841(KeyEvent e,VoidCallback toggle){
  if(shortcutEventReservedForInput(e)||shortcutFromEvent(e)!='play')return KeyEventResult.ignored;
  if(e is KeyDownEvent)toggle();
  return KeyEventResult.handled;
}

/// Transport preempts non-editable controls, but never input/IME text.
KeyEventResult handleWorkspaceTransport941(KeyEvent e,VoidCallback toggle){
  if(shortcutFromEvent(e)!='play'||e.character?.runes.any((r)=>r>127)==true)return KeyEventResult.ignored;
  final focus=FocusManager.instance.primaryFocus;
  for(final node in [if(focus!=null)focus,...?focus?.ancestors]){
    final c=node.context;if(c==null||!c.mounted)continue;
    if(c.widget is EditableText||c.findAncestorStateOfType<EditableTextState>()!=null)return KeyEventResult.ignored;
  }
  if(e is KeyDownEvent&&!e.synthesized)toggle();
  return KeyEventResult.handled;
}
