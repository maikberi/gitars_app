import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart';
Future<void> main()async{
 for(final path in ['/','/akkordi/popular/','/akkordi/','/akkordi/new/']){
 final r=await http.get(Uri.parse('https://amdm.ru$path'));
 final d=parse(utf8.decode(r.bodyBytes,allowMalformed:true));
 print('PAGE $path ${r.statusCode} ${d.querySelectorAll("h1,h2,h3").map((e)=>e.text.trim()).take(16)}');
 for(final e in d.querySelectorAll('a,li,button').where((e)=>RegExp('^(Новинки|Популярные песни|Песни по тематике|Популярные исполнители|Новые подборы)\$').hasMatch(e.text.trim())).take(14)){print('NAV ${e.outerHtml}');}
 print('TAB ${d.querySelectorAll('[class*=tema],[class*=theme],[class*=tab]').map((e)=>e.className).toSet().take(18)}');
 print('ROW ${d.querySelector("td.artist_name")?.parent?.outerHtml.replaceAll(RegExp(r"\s+")," ")}');
 print('FEED ${d.querySelectorAll("a[href]").where((e)=>e.attributes["href"]!.contains("/akkordi/")).take(14).map((e)=>e.attributes["href"])}');
 }
}
