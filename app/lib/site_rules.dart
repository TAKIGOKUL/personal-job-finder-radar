// The tabs, companies and patterns every list uses. First taken from the earlier website; edit them here.
const siteRulesJson = r'''
{
 "minMonthly": 25000,
 "tech": [
  "AI/ML",
  "Web Dev",
  "Software Dev",
  "Mobile",
  "Data",
  "DevOps/Cloud",
  "Design",
  "Product"
 ],
 "tabs": [
  {
   "id": "kochi",
   "label": "Kochi",
   "lede": "Kochi, Infopark, Kakkanad and the rest of Ernakulam."
  },
  {
   "id": "tvm",
   "label": "Trivandrum",
   "lede": "Technopark, Kazhakoottam and Thiruvananthapuram."
  },
  {
   "id": "bangalore",
   "label": "Bangalore",
   "lede": "Bengaluru offices and hybrid roles."
  },
  {
   "id": "elsewhere",
   "label": "India & remote",
   "lede": "Other Indian cities, and remote roles you can do from India."
  },
  {
   "id": "walkin",
   "label": "Walk-in drives",
   "lede": "Walk-in interviews and hiring drives in Kerala, Chennai / Tamil Nadu and Bangalore. Low or unlisted pay is kept here so you can judge each drive."
  },
  {
   "id": "mnc",
   "label": "Big companies",
   "lede": "The biggest IT employers hiring freshers in India: their programs, where each stands, and the openings found so far."
  },
  {
   "id": "germany",
   "label": "Germany (visa)",
   "lede": "Tech roles in Germany whose employers offer visa sponsorship, mostly through the EU Blue Card."
  },
  {
   "id": "elapsed",
   "label": "Elapsed (2d)",
   "lede": "Roles whose deadline passed in the last 2 days. Some employers still accept late applications."
  },
  {
   "id": "referrals",
   "label": "Referrals",
   "lede": "Posts from your private referral group, kept in this browser and, when you sign in, in your own account. Each is hidden after its deadline, or 30 days after you add it if it has none."
  }
 ],
 "statusFilters": [
  [
   "all",
   "All"
  ],
  [
   "open",
   "Hiring now"
  ],
  [
   "rolling",
   "Rolling"
  ],
  [
   "watch",
   "Watch"
  ]
 ],
 "companyGroups": [
  [
   "svc",
   "IT services & consulting"
  ],
  [
   "tech",
   "Global tech & product"
  ],
  [
   "prod",
   "Indian product companies"
  ],
  [
   "rd",
   "Chips & engineering R&D"
  ],
  [
   "ker",
   "Kerala hubs"
  ]
 ],
 "re": {
  "WALKIN_RE": "walk[\\s-]?in|hiring drive|recruitment drive|interview drive",
  "REGION_RE": "kerala|kochi|cochin|ernakulam|kakkanad|infopark|aluva|kalamassery|trivandrum|thiruvananthapuram|technopark|kazhakoottam|kozhikode|calicut|thrissur|kollam|kannur|palakkad|kottayam|tamil nadu|chennai|coimbatore|madurai|trichy|tiruchirappalli|salem|tidel|bangalore|bengaluru",
  "INDIA_RE": "india|kerala|kochi|cochin|ernakulam|kakkanad|infopark|aluva|kalamassery|palarivattom|trivandrum|thiruvananthapuram|technopark|kazhakoottam|kozhikode|calicut|thrissur|kollam|kannur|kottayam|palakkad|tamil nadu|chennai|coimbatore|madurai|trichy|bangalore|bengaluru|karnataka|mysore|mangalore|hyderabad|telangana|pune|mumbai|maharashtra|miraj|nagpur|delhi|noida|gurugram|gurgaon|haryana|kolkata|west bengal|gujarat|ahmedabad|goa|jaipur|chandigarh|indore|bhubaneswar|lucknow|visakhapatnam|uttar pradesh|pan india",
  "REMOTE_RE": "remote|work from home|\\bwfh\\b",
  "OPEN_RE": "everywhere|worldwide|anywhere|global|asia|apac",
  "FOREIGN_RE": "united states|\\busa?\\b|u\\.s\\.|san francisco|new york|london|united kingdom|\\buk\\b|canada|australia|singapore|dubai|\\buae\\b|germany|berlin|munich|europe|\\beu\\b|philippines|hong kong|china|hangzhou|japan|france|paris|netherlands|ireland",
  "GERMANY_RE": "germany|deutschland|berlin|m[üu]nchen|munich|hamburg|frankfurt|k[öo]ln|cologne|stuttgart|d[üu]sseldorf|leipzig|dresden|karlsruhe|n[üu]rnberg|nuremberg|bonn|hannover|potsdam|darmstadt|heidelberg|mannheim|bochum|aachen|bremen|essen|dortmund"
 },
 "companies": [
  {
   "name": "TCS",
   "re": "\\btcs\\b|tata consultancy",
   "grp": "svc",
   "prog": "TCS NQT (Ninja / Digital / Prime)",
   "st": "closed",
   "stx": "Registration closed",
   "note": "November NQT registration closed 12 Nov; the test is on 24 Nov. Watch for the next NQT cycle.",
   "url": "https://www.tcs.com/careers/india"
  },
  {
   "name": "Infosys",
   "re": "infosys",
   "grp": "svc",
   "prog": "Systems Engineer / Specialist Programmer",
   "st": "rolling",
   "stx": "Hiring",
   "note": "Plans 20,000+ fresher hires in FY27. Off-campus roles open on its careers site.",
   "url": "https://career.infosys.com/joblist"
  },
  {
   "name": "Wipro",
   "re": "wipro",
   "grp": "svc",
   "prog": "Elite NLTH, Developer L1, AI Engineer L1",
   "st": "rolling",
   "stx": "Rolling",
   "note": "No fixed fresher target. Your Wipro career alerts already feed this page.",
   "url": "https://careers.wipro.com/"
  },
  {
   "name": "Cognizant",
   "re": "cognizant",
   "grp": "svc",
   "prog": "GenC / GenC Next / GenC Pro",
   "st": "open",
   "stx": "Drive listed",
   "note": "GenC Analyst Trainee off-campus drive posted 4 Nov on job sites. Confirm on the careers page.",
   "url": "https://careers.cognizant.com/in/en"
  },
  {
   "name": "Accenture",
   "re": "accenture",
   "grp": "svc",
   "prog": "Associate Software Engineer (ASE)",
   "st": "open",
   "stx": "Roles listed",
   "note": "ASE and associate developer roles seen in November listings.",
   "url": "https://www.accenture.com/in-en/careers"
  },
  {
   "name": "Capgemini",
   "re": "capgemini",
   "grp": "svc",
   "prog": "Analyst / Associate Software Engineer",
   "st": "open",
   "stx": "Roles listed",
   "note": "Associate Software Engineer (Bangalore) and 2026-batch analyst roles seen in November.",
   "url": "https://www.capgemini.com/in-en/careers/"
  },
  {
   "name": "HCLTech",
   "re": "\\bhcl",
   "grp": "svc",
   "prog": "Graduate Engineer Trainee / TechBee",
   "st": "none",
   "stx": "Watch",
   "note": "No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://www.hcltech.com/careers"
  },
  {
   "name": "Tech Mahindra",
   "re": "tech ?mahindra",
   "grp": "svc",
   "prog": "Associate Software Engineer",
   "st": "none",
   "stx": "Watch",
   "note": "No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://careers.techmahindra.com/"
  },
  {
   "name": "LTIMindtree",
   "re": "ltimindtree|lti ?mindtree",
   "grp": "svc",
   "prog": "Graduate Engineer Trainee",
   "st": "none",
   "stx": "Watch",
   "note": "No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://www.ltimindtree.com/careers/"
  },
  {
   "name": "Deloitte USI",
   "re": "deloitte",
   "grp": "svc",
   "prog": "Analyst Trainee (Technology) via NLA",
   "st": "closed",
   "stx": "Next cycle",
   "note": "The 2026-batch NLA closed in January. The next intake is expected in the coming months.",
   "url": "https://www.deloitte.com/in/en/careers.html"
  },
  {
   "name": "PwC India",
   "re": "\\bpwc\\b|pricewaterhouse",
   "grp": "svc",
   "prog": "Associate, Technology / AC",
   "st": "none",
   "stx": "Watch",
   "note": "No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://www.pwc.in/careers.html"
  },
  {
   "name": "Persistent",
   "re": "persistent systems|\\bpersistent\\b",
   "grp": "svc",
   "prog": "Graduate Engineer Trainee",
   "st": "none",
   "stx": "Watch",
   "note": "Usually runs drives in spring. No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://www.persistent.com/careers/"
  },
  {
   "name": "Mphasis",
   "re": "mphasis",
   "grp": "svc",
   "prog": "Associate Software Engineer",
   "st": "none",
   "stx": "Watch",
   "note": "Usually runs drives in spring. No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://careers.mphasis.com/"
  },
  {
   "name": "Hexaware",
   "re": "hexaware",
   "grp": "svc",
   "prog": "Graduate Engineer Trainee",
   "st": "none",
   "stx": "Watch",
   "note": "Usually runs drives in early summer. No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://hexaware.com/careers/"
  },
  {
   "name": "Coforge",
   "re": "coforge",
   "grp": "svc",
   "prog": "Graduate Engineer Trainee",
   "st": "none",
   "stx": "Watch",
   "note": "No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://www.coforge.com/careers"
  },
  {
   "name": "Thoughtworks",
   "re": "thoughtworks",
   "grp": "svc",
   "prog": "Graduate Developer",
   "st": "none",
   "stx": "Watch",
   "note": "No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://www.thoughtworks.com/careers"
  },
  {
   "name": "Amazon",
   "re": "amazon|\\baws\\b",
   "grp": "tech",
   "prog": "SDE I / Applied Scientist I",
   "st": "open",
   "stx": "Roles listed",
   "note": "SDE I for 2026 grads listed in Bengaluru, Hyderabad and Chennai.",
   "url": "https://www.amazon.jobs/en/search?base_query=software+development+engineer&loc_query=India"
  },
  {
   "name": "Microsoft",
   "re": "microsoft",
   "grp": "tech",
   "prog": "Software Engineer (new college grad)",
   "st": "rolling",
   "stx": "Rolling",
   "note": "Software Engineer Apprenticeship for the 2026 batch: apply by 31 Dec. Early-career SWE roles also appear; search “new college graduate”.",
   "url": "https://jobs.careers.microsoft.com/global/en/search?q=new%20college%20graduate&lc=India"
  },
  {
   "name": "Google",
   "re": "google",
   "grp": "tech",
   "prog": "Software Engineer, University Graduate / Internships",
   "st": "open",
   "stx": "Roles listed",
   "note": "21 Nov web search: Forward Deployed Engineer Intern 2027 and Student Researcher 2027 (Bengaluru), plus a Software Engineer, Search role. Filter by Early career or Intern, India.",
   "url": "https://www.google.com/about/careers/applications/jobs/results/?location=India&target_level=EARLY"
  },
  {
   "name": "IBM",
   "re": "\\bibm\\b",
   "grp": "tech",
   "prog": "Associate Developer / Associate System Engineer",
   "st": "open",
   "stx": "Roles listed",
   "note": "27 Dec: Associate System Engineer (Bangalore) is the one public entry-level role on IBM’s careers feed.",
   "url": "https://www.ibm.com/careers/search"
  },
  {
   "name": "Oracle",
   "re": "oracle",
   "grp": "tech",
   "prog": "Associate Software / Support Engineer, MTS",
   "st": "open",
   "stx": "Roles listed",
   "note": "Associate Support Engineer seen in Bangalore. No dated SWE posting confirmed.",
   "url": "https://careers.oracle.com/"
  },
  {
   "name": "SAP Labs",
   "re": "\\bsap\\b",
   "grp": "tech",
   "prog": "Associate Developer",
   "st": "none",
   "stx": "Watch",
   "note": "No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://jobs.sap.com/"
  },
  {
   "name": "Adobe",
   "re": "adobe",
   "grp": "tech",
   "prog": "Member of Technical Staff (MTS)",
   "st": "none",
   "stx": "Watch",
   "note": "No new fresher or intern role in the 21 Nov web search. Last seen: SDE, Noida (posted 10 Sep). Set a job alert on the careers site.",
   "url": "https://careers.adobe.com/us/en"
  },
  {
   "name": "Meta",
   "re": "\\bmeta\\b|facebook",
   "grp": "tech",
   "prog": "Software Engineer (University Grad) / Intern",
   "st": "none",
   "stx": "Watch",
   "note": "No India fresher or intern opening found on 21 Nov; Meta hires few freshers in India (mostly Bengaluru and Hyderabad). Set an alert.",
   "url": "https://www.metacareers.com/jobs?offices[0]=Bangalore%2C%20India&offices[1]=Hyderabad%2C%20India"
  },
  {
   "name": "Salesforce",
   "re": "salesforce",
   "grp": "tech",
   "prog": "AMTS, Software Engineering",
   "st": "open",
   "stx": "Intake open",
   "note": "2026-batch AMTS intake rounds reported for Bengaluru and Hyderabad.",
   "url": "https://careers.salesforce.com/en/jobs/?country=India"
  },
  {
   "name": "Cisco",
   "re": "cisco",
   "grp": "tech",
   "prog": "Software Engineer (India, evergreen)",
   "st": "open",
   "stx": "Roles listed",
   "note": "Full Stack fresher role posted 13 Nov in Bengaluru. Some requisitions already closed.",
   "url": "https://jobs.cisco.com/"
  },
  {
   "name": "Atlassian",
   "re": "atlassian",
   "grp": "tech",
   "prog": "Graduate Software Engineer",
   "st": "rolling",
   "stx": "Rolling",
   "note": "Graduate SWE roles appear through the year.",
   "url": "https://www.atlassian.com/company/careers/all-jobs"
  },
  {
   "name": "Uber",
   "re": "\\buber\\b",
   "grp": "tech",
   "prog": "Software Engineer I",
   "st": "rolling",
   "stx": "Rolling",
   "note": "Entry SWE and data roles in Bengaluru and Hyderabad.",
   "url": "https://www.uber.com/in/en/careers/"
  },
  {
   "name": "Intuit",
   "re": "intuit\\b",
   "grp": "tech",
   "prog": "Software Engineer 1",
   "st": "rolling",
   "stx": "Rolling",
   "note": "Software Engineer 1 roles seen in Bangalore.",
   "url": "https://jobs.intuit.com/"
  },
  {
   "name": "ServiceNow",
   "re": "servicenow",
   "grp": "tech",
   "prog": "Associate Software Engineer",
   "st": "rolling",
   "stx": "Rolling",
   "note": "Associate SWE and QA roles in Hyderabad.",
   "url": "https://careers.servicenow.com/"
  },
  {
   "name": "Flipkart",
   "re": "flipkart",
   "grp": "prod",
   "prog": "SDE 1",
   "st": "rolling",
   "stx": "Rolling",
   "note": "Online test, machine-coding round, two DSA rounds, then hiring manager.",
   "url": "https://www.flipkartcareers.com/"
  },
  {
   "name": "Zoho",
   "re": "\\bzoho\\b",
   "grp": "prod",
   "prog": "Member Technical Staff / Zoho Schools",
   "st": "rolling",
   "stx": "Rolling",
   "note": "Often posts openings quietly in December.",
   "url": "https://www.zoho.com/careers/"
  },
  {
   "name": "Freshworks",
   "re": "freshworks",
   "grp": "prod",
   "prog": "Associate Software Engineer",
   "st": "rolling",
   "stx": "Rolling",
   "note": "Often posts openings quietly in December.",
   "url": "https://www.freshworks.com/company/careers/"
  },
  {
   "name": "PhonePe",
   "re": "phonepe",
   "grp": "prod",
   "prog": "Software Engineer / Graduate Trainee",
   "st": "rolling",
   "stx": "Rolling",
   "note": "Backend and mobile roles. Often posts in December.",
   "url": "https://www.phonepe.com/careers/"
  },
  {
   "name": "Intel",
   "re": "\\bintel\\b",
   "grp": "rd",
   "prog": "Graduate / Software Engineer",
   "st": "none",
   "stx": "Watch",
   "note": "No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://jobs.intel.com/"
  },
  {
   "name": "Qualcomm",
   "re": "qualcomm",
   "grp": "rd",
   "prog": "Engineering intern → Associate Engineer",
   "st": "rolling",
   "stx": "Rolling",
   "note": "Hyderabad, Bangalore and Chennai internships with high full-time conversion.",
   "url": "https://careers.qualcomm.com/"
  },
  {
   "name": "NVIDIA",
   "re": "nvidia",
   "grp": "rd",
   "prog": "New College Grad (SWE, AI)",
   "st": "none",
   "stx": "Watch",
   "note": "Fall new-grad requisitions are mostly closed. India roles appear on its Workday site.",
   "url": "https://nvidia.wd5.myworkdayjobs.com/NVIDIAExternalCareerSite"
  },
  {
   "name": "Samsung R&D",
   "re": "samsung",
   "grp": "rd",
   "prog": "Software Engineer (SRI-B / SRI-N)",
   "st": "none",
   "stx": "Watch",
   "note": "Mostly campus hiring. No off-campus opening found.",
   "url": "https://research.samsung.com/careers"
  },
  {
   "name": "Bosch (BGSW)",
   "re": "bosch",
   "grp": "rd",
   "prog": "Associate Software Engineer",
   "st": "none",
   "stx": "Watch",
   "note": "No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://www.bosch-softwaretechnologies.com/en/careers/"
  },
  {
   "name": "KPIT",
   "re": "kpit",
   "grp": "rd",
   "prog": "Graduate Engineer Trainee",
   "st": "none",
   "stx": "Watch",
   "note": "No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://www.kpit.com/careers/"
  },
  {
   "name": "L&T Technology Services",
   "re": "l&t technology|\\bltts\\b",
   "grp": "rd",
   "prog": "Graduate Engineer Trainee",
   "st": "none",
   "stx": "Watch",
   "note": "No fresher role found on 21 Nov. Set a job alert on the careers site.",
   "url": "https://www.ltts.com/careers"
  },
  {
   "name": "Tata Elxsi",
   "re": "tata elxsi",
   "grp": "rd",
   "prog": "Graduate Engineer Trainee",
   "st": "none",
   "stx": "Experienced only",
   "note": "Current Trivandrum openings ask for 3+ years.",
   "url": "https://www.tataelxsi.com/careers/job-openings"
  },
  {
   "name": "UST",
   "re": "\\bust\\b|ust global",
   "grp": "ker",
   "prog": "Developer I / internships",
   "st": "rolling",
   "stx": "Kerala hub",
   "note": "Big in Trivandrum and Kochi. DevOps internships ran in TVM this year.",
   "url": "https://careers.ust.com/"
  },
  {
   "name": "EY GDS",
   "re": "\\bey\\b|ernst|ey gds",
   "grp": "ker",
   "prog": "Associate / Technology Consulting intern",
   "st": "rolling",
   "stx": "Kerala hub",
   "note": "Kochi and Trivandrum centres. Tech consulting internships listed for 2026.",
   "url": "https://www.ey.com/en_in/careers"
  },
  {
   "name": "IBS Software",
   "re": "ibs software",
   "grp": "ker",
   "prog": "Trainee Engineer / Data Engineer",
   "st": "rolling",
   "stx": "Kerala hub",
   "note": "Technopark and Kochi offices. Experience isn't stated on current data roles.",
   "url": "https://www.ibsplc.com/careers"
  }
 ]
}
''';
