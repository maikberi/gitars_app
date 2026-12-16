import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart';
Future<void> main()async{
 for(final path in ['/akkordi/tematika/','/chords/','/akkordi/popular/','/akkordi/']){
 final r=await http.get(Uri.parse('https://amdm.ru$path'));
 final d=parse(utf8.decode(r.bodyBytes,allowMalformed:true));
 print('PAGE $path ${r.statusCode} ${d.querySelectorAll("h1,h2,h3").map((e)=>e.text.trim()).take(16)}');
 for(final e in d.querySelectorAll('table').take(4)){print('FEED ${e.className} ${e.querySelectorAll("tr").length} ${e.querySelector("tr")?.outerHtml.replaceAll(RegExp(r"\s+")," ")}');}
 print('META ${d.querySelectorAll("a[href]").where((a)=>a.attributes["href"]!.contains("/akkordi/") && a.text.trim().isNotEmpty).take(18).map((e)=>e.text.trim()).toList()}');
 for(final e in d.querySelectorAll('a[href]').where((a)=>a.attributes["href"]!.contains("/akkordi/") && a.text.trim().isNotEmpty).skip(6).take(2)){print('ITEM ${e.parent?.outerHtml.replaceAll(RegExp(r"\s+")," ").substring(0, (e.parent!.outerHtml.replaceAll(RegExp(r"\s+")," ").length).clamp(0,900))}');}
 }
}
