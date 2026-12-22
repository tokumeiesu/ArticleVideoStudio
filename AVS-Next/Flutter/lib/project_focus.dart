import 'core.dart';
/// Project-local editor focus. Consumer IDs identify views, not folder types.
/// Layout/preset preferences never own these references.
class ProjectFocus {
  ProjectFocus(this._node);
  final Json? Function(String?) _node;
  final Map<String,String> _folders={};
  int _generation=0;
  int get generation=>_generation;
  bool _valid(String? id){final n=_node(id);return n!=null&&n['asset']==null;}
  String? folder(String consumer)=>_valid(_folders[consumer])?_folders[consumer]:null;
  bool setFolder(String consumer,String? id){
    if(consumer.isEmpty||id!=null&&!_valid(id))return false;
    if(_folders[consumer]==id)return true;
    if(id==null){_folders.remove(consumer);}else{_folders[consumer]=id;}
    _generation++;return true;
  }
  void prune(){final count=_folders.length;_folders.removeWhere((_,id)=>!_valid(id));if(count!=_folders.length)_generation++;}
  void clear(){if(_folders.isNotEmpty){_folders.clear();_generation++;}}
}
