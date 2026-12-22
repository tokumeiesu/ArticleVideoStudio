const whisperLanguages797 = <String,String>{
  'auto':'自動判定','ja':'日本語','en':'英語','zh':'中国語','ko':'韓国語',
  'fr':'フランス語','es':'スペイン語','de':'ドイツ語',
};
String checkedWhisperLanguage797(String language) {
  if (!whisperLanguages797.containsKey(language)) throw const FormatException('Whisperの言語指定が不正です');
  return language;
}

