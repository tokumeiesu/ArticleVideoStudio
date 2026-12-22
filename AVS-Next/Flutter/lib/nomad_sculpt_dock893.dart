import 'package:flutter/material.dart';
import 'modeling_docks.dart';

Widget buildNomadSculptDock893(String placement) =>
    NomadSculptDock893(key:ValueKey('nomad_sculpt:$placement'));

class NomadSculptDock893 extends StatelessWidget {
  const NomadSculptDock893({super.key});
  @override Widget build(BuildContext context)=>const ModelingDock('nomad893');
}
