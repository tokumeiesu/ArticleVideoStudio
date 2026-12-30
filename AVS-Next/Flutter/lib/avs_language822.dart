import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'avs_gui_l10n.g.dart';

Locale parseAvsLocale822(String code){
 final parts=code.split('-');
 if(parts.length==2)return Locale.fromSubtags(languageCode:parts[0],scriptCode:parts[1]);
 return Locale(code);
}
String avsLocaleKey822(Locale locale){
 final script=locale.scriptCode;
 if(script!=null&&script.isNotEmpty)return '${locale.languageCode}-$script';
 return locale.languageCode;
}

/// Choices come from the shared catalog, not from individual docks.
class AvsLanguage822 {
 const AvsLanguage822._(this.id,this.locale,this.displayName);
 static const system=AvsLanguage822._('system',null,'');
 final String id;
 final Locale? locale;
 final String displayName;
 static const _preferredOrder=['ja','en','zh','zh-Hant','ko','es','fr','de','pt','it','ru'];
 static final values=<AvsLanguage822>[system,
   for(final code in [
     ..._preferredOrder.where(avsLocaleNames.containsKey),
     ...avsLocaleNames.keys.where((id)=>!_preferredOrder.contains(id)),
   ])
     AvsLanguage822._(code,parseAvsLocale822(code),avsLocaleNames[code]!)];
 static AvsLanguage822 get japanese=>parse('ja');
 static AvsLanguage822 get english=>parse('en');
 static AvsLanguage822 parse(Object? raw)=>values.firstWhere((v)=>v.id==raw,orElse:()=>system);
}

final avsLocales822=AvsLanguage822.values.map((choice)=>choice.locale).whereType<Locale>().toList(growable:false);
Locale resolveAvsLocale822(List<Locale>? locales,Iterable<Locale> supported){
 const hantRegions={'TW','HK','MO'};
 for(final requested in locales??const <Locale>[]){
  final script=requested.scriptCode;
  if(script!=null&&script.isNotEmpty){
   for(final local in supported){
    if(requested.languageCode==local.languageCode&&script==local.scriptCode)return local;
   }
  }
  if(requested.languageCode=='zh'&&(script==null||script.isEmpty)){
   final wantHant=hantRegions.contains(requested.countryCode?.toUpperCase());
   for(final local in supported){
    if(local.languageCode=='zh'&&(wantHant?local.scriptCode=='Hant':local.scriptCode==null))return local;
   }
  }
  for(final local in supported){
   if(requested.languageCode==local.languageCode&&local.scriptCode==null)return local;
  }
  for(final local in supported){
   if(requested.languageCode==local.languageCode)return local;
  }
 }
 return const Locale('ja');
}

class AvsUi822 {
 const AvsUi822(this.locale);
 final Locale locale;
 static const delegate=_AvsUiDelegate822();
 static AvsUi822 of(BuildContext context)=>Localizations.of<AvsUi822>(context,AvsUi822)??const AvsUi822(Locale('ja'));

 static final _placeholder=RegExp(r'\{([A-Za-z][A-Za-z0-9_]*)\}');
 String message(String id,[Map<String,Object?> arguments=const {}]){
  final key=avsLocaleKey822(locale);
  final text=avsGuiMessages[key]?[id]??avsGuiMessages[locale.languageCode]?[id]??avsGuiMessages['ja']?[id];
  if(text==null)throw ArgumentError.value(id,'id','Unknown GUI message');
  final expected={for(final match in _placeholder.allMatches(text))match.group(1)!};
  if(expected.length!=arguments.length||!expected.every(arguments.containsKey)){
   throw ArgumentError.value(arguments.keys.toList(),'arguments','Unexpected GUI arguments, expected: $expected');
  }
  return text.replaceAllMapped(_placeholder,(m)=>arguments[m.group(1)]?.toString()??'');
 }

 /// Compatibility for legacy display labels while migrating to message IDs.
 String text(String japanese,[String? english]){
  final variant=english==null?null:avsLegacyGuiAliases['$japanese\u0000$english'];
  final id=variant??avsLegacyGuiAliases[japanese];
  final key=avsLocaleKey822(locale);
  if(id!=null){
   if(english!=null&&key=='en'&&variant==null)return english;
   return message(id);
  }
  return key=='en'?(english??japanese):japanese;
 }
}

class _AvsUiDelegate822 extends LocalizationsDelegate<AvsUi822> {
 const _AvsUiDelegate822();
 @override bool isSupported(Locale locale)=>avsLocaleNames.containsKey(avsLocaleKey822(locale))||avsLocaleNames.containsKey(locale.languageCode);
 @override Future<AvsUi822> load(Locale locale)=>SynchronousFuture(AvsUi822(locale));
 @override bool shouldReload(_AvsUiDelegate822 old)=>false;
}
String avsText822(BuildContext context,String japanese,[String? english])=>AvsUi822.of(context).text(japanese,english);
String avsMessage822(BuildContext context,String id)=>AvsUi822.of(context).message(id);
String avsFormat822(BuildContext context,String id,Map<String,Object?> arguments)=>AvsUi822.of(context).message(id,arguments);



/// Translate known user-facing diagnostics without changing unknown source text,
/// identifiers, file paths, or the diagnostic data stored in the project.
String avsDiagnostic822(BuildContext context,String original) =>
  localizeAvsDiagnostic822(AvsUi822.of(context),original);
String localizeAvsDiagnostic822(AvsUi822 ui,String original){
 // Preserve original detail and never infer a translation from a partial match.
 for(final (prefix,wrapper) in [
  ('Bad state: ','diagnostic.wrapper.invalidState'),
  ('FormatException: ','diagnostic.wrapper.invalidInput'),
 ]){
  if(original.startsWith(prefix)){
   final detail=original.substring(prefix.length);
   final known=avsExactGuiDiagnostics[detail];
   if(known!=null)return ui.message(wrapper,{'detail':ui.message(known)});
  }
 }
 final exact=avsExactGuiDiagnostics[original];
 if(exact!=null)return ui.message(exact);
 for(final entry in avsPrefixGuiDiagnostics.entries){
  if(original.startsWith(entry.key)){
   return ui.message(entry.value,{'detail':original.substring(entry.key.length)});
  }
 }
 return original;
}
