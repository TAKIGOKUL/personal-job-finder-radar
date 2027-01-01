// Generated from scraper/radar.py by tool/scraper_rules.py. Do not edit.
const scraperRulesJson = r'''
{
 "cats": [
  [
   "Design",
   "\\b(ui|ux|u[ix]\\s*[/&-]?\\s*u[ix]|user (experience|interface)|graphics?|product|web(site)?|visual|motion|interaction|creative|multimedia|figma)\\b.{0,25}\\bdesign(er|ers|ing)?\\b(?!\\s*(engineer|verification))|\\bux (research\\w*|writer)\\b"
  ],
  [
   "Product",
   "\\b(product|business) (data )?analysts?\\b|\\bproduct (analytics|associate|operations analyst)\\b|\\bproduct\\b.{0,20}\\banalyst\\b"
  ],
  [
   "AI/ML",
   "\\b(ai|a\\.i\\.|ml|machine learning|deep learning|gen ?ai|generative|llm|nlp|computer vision|data scien(?:ce|tists?)|artificial intelligence|mlops|prompt|agentic|research (engineer|scientist|intern))\\b"
  ],
  [
   "Data",
   "\\b(data (engineer|analyst|analytics)|analytics|business intelligence|\\bbi\\b|power bi|sql|etl|big data|data annotation)\\b"
  ],
  [
   "DevOps/Cloud",
   "\\b(devops|cloud|linux|unix|red ?hat|rhel|openshift|docker|sre|site reliability|aws|azure|gcp|kubernetes|platform engineer|infrastructure|system(s)? (admin\\w*|engineer)|network (engineer|admin\\w*)|cyber ?security|security engineer|support engineer|technical support|it support)\\b"
  ],
  [
   "Mobile",
   "\\b(android|ios|flutter|react native|mobile|kotlin|swift)\\b"
  ],
  [
   "Web Dev",
   "\\b(web|front ?end|frontend|full ?stack|fullstack|react|angular|vue|node|php|laravel|mern|mean|django|wordpress|ui developer|javascript|typescript|next\\.?js|shopify)\\b"
  ],
  [
   "Software Dev",
   "\\b(software|developer|programmer|sde|swe|engineer(ing)? (intern|trainee)|coder|java|python|\\.net|dotnet|c\\+\\+|golang|rust|qa|quality (assurance|engineer)|test(ing)? engineer|tester|automation|embedded|firmware|application developer|salesforce developer|sap (abap|developer)|rpa|graduate engineer trainee|get\\b|technical intern|it trainee|apprentice)\\b"
  ],
  [
   "Software Dev",
   "^(?![\\s\\S]*\\b(civil|mechanical|electrical|electronics|structural|site|rebar|detailing|hvac|mep|production|manufacturing|maintenance|instrumentation|plumbing|chemical|automobile|automotive|planning|estimation|fa[cç]ade|bim|mining|marine|biomedical|textile|safety|service|sales|field|pcb|hardware|electro\\w*|repair|quality|project|design|highway|water|energy|power|solar|supply chain|machine(?! learning)|drawing|fabrication|metallurgy)\\b)[\\s\\S]*\\b(junior|jr\\.?) engineers?\\b"
  ]
 ],
 "nonTech": "\\b(sales|marketing|recruiter|hr\\b|human resources|account(ant|ing)|finance|bpo|voice process|customer (service|support|care)|tele ?call|counsel|teacher|faculty|nurse|driver|delivery|content writer|video|business development|operations executive|front office|receptionist|legal|procurement|logistics|warehouse|admission)\\b",
 "senior": "\\b(senior|sr\\.?|lead|principal|staff|manager|director|architect|head|vp|vice president|chief|expert|consultant ii|ii|iii|iv|[3-9]\\+? ?(yrs|years)|10\\+)\\b|\\b(engineer|developer|analyst|scientist|sde)\\s*[-]?\\s*[2-5]\\b",
 "fresh": "fresher|freshers|\\bintern(ship)?s?\\b|trainee|graduate|entry[- ]?level|junior|\\bjr\\.?\\b|associate|apprentice|new ?grad|campus|0\\s*[-–to]+\\s*[12]\\s*(yrs?|years?)|\\b20(25|26|27|28)\\b|batch|\\bl1\\b|engineer i\\b|developer i\\b|sde[- ]?(1|i)\\b|\\bget\\b|beginner|early career|university"
}
''';
