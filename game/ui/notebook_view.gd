class_name NotebookView
extends RefCounted
## Pure notebook projections. No command, quote preparation or historical rewrite.
static func t(key: String, args: Dictionary = {}) -> String:
 return UiText.localized("notebook."+key,args,key)
static func source(id: String, value: String) -> String:
 return LocaleService.current.source_text(id,value) if LocaleService.current else value
static func name(actor: String, value: String) -> String:
 return source("actor."+actor,value)
static func notes(session: GameSession) -> Array[Dictionary]:
 var state := session.knowledge.snapshot()
 var refs: Dictionary=session.config.section("ui").get("notebook_layout",{}).get("note_refs",{})
 var initial: Array=session.config.section("social").initial_notes
 var result: Array[Dictionary]=[]
 for original in state.notes:
  var display := str(original)
  var chapter := ""
  var candidates: Array[Dictionary]=[]
  for fact in state.facts:
   var record: Dictionary=state.facts[fact]
   var linked: bool=record.get("note","")==original or (fact=="START_ROUTINE" and record.source=="initial" and original in initial)
   if not linked:continue
   candidates.append({"fact":fact,"source":str(record.source)})
  # Flat legacy note arrays do not identify their fact. Ambiguity is not provenance.
  if candidates.size()==1:
   display=source(str(refs.get(candidates[0].fact,"")),display)
   if str(candidates[0].source).begins_with("conversation_"):chapter=str(candidates[0].source).get_slice("/",0)
  result.append({"text":display,"chapter":chapter})
 # Compatibility IDs only select presentation; assertions remain the sole fact owner.
 for fact in session.knowledge.aliases:
  if not refs.has(fact):continue
  var record:=session.knowledge.record(StringName(fact))
  if record.is_empty():continue
  var ref: String=str(refs[fact])
  var canonical: String=str(session.config.data.get("locale_ar",{}).get("messages",{}).get(ref,""))
  if canonical.is_empty():continue
  result.append({"text":source(ref,canonical),"chapter":str(record.source).get_slice("/",0) if str(record.source).begins_with("conversation_") else ""})
 return result
static func _localized_fallback(ref: String, ar_text: String, en_text: String = "") -> String:
 if LocaleService.current!=null:
  if not ref.is_empty():
   var translated := LocaleService.current.text(ref,{},"")
   if not translated.is_empty():return translated
  if not LocaleService.current.rtl() and not en_text.is_empty():return en_text
 return ar_text
static func people(session: GameSession) -> Array[Dictionary]:
 var result := session.notebook_people()
 for person in result:
  var actor := str(person.get("actor_id",""))
  person.name=name(actor,str(person.name))
  if actor=="abdul_karim":person.stage=t("landlord")
  else:person.stage=source(str(person.get("stage_ref","")),str(person.stage))
  person["affection"]=float(person.get("affection",0.0))
  person["show_romance"]=bool(person.get("show_romance",false))
  person["committed"]=bool(person.get("committed",false))
  if person.show_romance:
   person["romance_stage"]=_localized_fallback(str(person.get("romance_stage_ref","")),str(person.get("romance_stage","")),str(person.get("romance_stage_en","")))
  else:
   person["romance_stage"]=""
  if not str(person.get("connection","")).is_empty() and actor in ["farid","youssef"] and (session.knowledge.has(&"WORK_TRIAL_APPOINTMENT") or session.knowledge.has(&"WORK_TRIAL_RESULT")):
   var other := "youssef" if actor=="farid" else "farid"
   person.connection=t("connection.result" if session.knowledge.has(&"WORK_TRIAL_RESULT") else "connection.trial",{"name":name(other,str(session.visitors.character(StringName(other)).name))})
  else:
   var thread: Dictionary=person.get("connection_thread",{})
   if not thread.is_empty():
    var other := str(thread.get("other",""))
    var other_profile := session.presence.profile(StringName(other))
    var other_name := name(other,str(other_profile.get("name",other)))
    var stage := str(thread.get("stage",""))
    var role := str(thread.get("role",""))
    var ref := "notebook.connection.thread."+stage+("."+role if not role.is_empty() else "")
    var ar_text := str(person.get("connection",""))
    var en_text := ""
    match stage:
     "delivered":en_text=("Checked in on %s" % other_name) if role=="sender" else ("Sent word to %s" % other_name)
     "reply":en_text=("Word coming back from %s" % other_name) if role=="sender" else ("Reply waiting for %s" % other_name)
     "request":en_text=("Asked after %s" % other_name) if role=="sender" else ("%s asked after them" % other_name)
    if LocaleService.current!=null and not LocaleService.current.text(ref,{"name":other_name},"").is_empty():
     person.connection=LocaleService.current.text(ref,{"name":other_name},ar_text)
    elif LocaleService.current!=null and not LocaleService.current.rtl() and not en_text.is_empty():
     person.connection=en_text
    else:
     person.connection=ar_text
 return result
static func reputation(session: GameSession) -> String:
 var rep := session.customer_experience.reputation(&"kiosk")
 var data := session.config.section("customer_experience")
 var category := "unrated" if not rep.rated else "good" if float(rep.score)>=float(data.good_above) else "poor" if float(rep.score)<float(data.poor_below) else "okay"
 return t("reputation",{"label":t("rep."+category)})
static func paragraph(label: RichTextLabel, value: String, direction: int=-1) -> void:
 # Paragraph formatting is native, not parsed BBCode: heard brackets stay literal.
 var rtl := direction==1
 if direction<0:
  rtl=LocaleService.current.rtl()
  for i in range(value.length()):
   var code := value.unicode_at(i)
   if code>=0x0590 and code<=0x08ff:rtl=true;break
   if (code>=65 and code<=90) or (code>=97 and code<=122):rtl=false;break
 label.push_paragraph(HORIZONTAL_ALIGNMENT_LEFT if label.is_layout_rtl()==rtl else HORIZONTAL_ALIGNMENT_RIGHT,Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR)
 label.add_text(value+"\n")
 label.pop()
static func readable_text(label: RichTextLabel, value: String) -> void:
 label.clear()
 for line in value.split("\n"):paragraph(label,line)
static func money(minor: int) -> String:return "%.2f" % (float(minor)/100.0)
static func accounts(session: GameSession) -> String:
 var now := session.clock.world_minutes
 var week := floorf(now/10080.0)*10080.0
 var report := session.accounts.summary(week,week+20160,false)
 var lines := PackedStringArray([t("business_open" if report.business_allowed else "business_suspended")])
 for row in report.rows:
  var remaining := int(row.gross)-int(row.paid)
  lines.append(t("obligation",{"label":source("notebook.lease."+str(row.lease),str(row.label)),"name":str(row.creditor_name),"status":t("covered" if remaining==0 else "overdue" if now>=float(row.due_at) else "upcoming"),"amount":money(remaining),"date":SupplierText.date(float(row.due_at))}))
  if row.creditor=="district" and remaining>0:lines.append(t("enforce",{"date":SupplierText.date(float(row.enforce_at))}))
 for promise in session.commitments.state.promises.values():
  if promise.status in ["pending","broken"]:lines.append(t("promise",{"status":t("status."+str(promise.status)),"date":SupplierText.date(float(promise.deadline))}))
 for loan in session.commitments.state.loans.values():
  if int(loan.principal)<=int(loan.paid):continue
  lines.append(t("loan",{"name":str(loan.creditor_name),"principal":money(int(loan.principal)),"amount":money(int(loan.principal)-int(loan.paid)),"date":SupplierText.date(float(loan.due_at))}))
 var ledger: Dictionary=session.accounts.state.supplier
 lines.append(t("supply_balance",{"prepaid":money(int(ledger.prepaid)),"owed":money(SupplierLedger.remaining(ledger))}))
 if session.contracts.state.active!="":
  var version: Dictionary=session.contracts.state.versions[session.contracts.state.active]
  lines.append(t("supply_next",{"date":SupplierText.date(SupplierContracts.next_time(version,now))}))
 for invoice in ledger.invoices.values():
  var remaining := int(invoice.total)-int(invoice.paid)
  if remaining>0:lines.append(t("supply_invoice",{"name":str(invoice.name),"amount":money(remaining),"date":SupplierText.date(float(invoice.due_at))}))
 return "\n\n".join(lines)
static func receipts(session: GameSession) -> Array[Dictionary]:
 var result: Array[Dictionary]=[]
 for receipt in session.accounts.state.receipts.values():
  var lines := PackedStringArray([t("receipt",{"id":str(receipt.id),"name":str(receipt.creditor_name),"date":SupplierText.date(float(receipt.at)),"amount":money(int(receipt.net))})])
  for line in receipt.lines:lines.append(t("receipt_line",{"start":SupplierText.date(float(line.start)),"end":SupplierText.date(float(line.end)),"gross":money(int(line.gross)),"discount":money(int(line.discount)),"net":money(int(line.net))}))
  result.append({"at":float(receipt.at),"id":"account:"+str(receipt.id),"text":"\n".join(lines)})
 for receipt in session.commitments.state.receipts.values():
  result.append({"at":float(receipt.at),"id":"commitment:"+str(receipt.id),"text":str(receipt.id)+" · "+SupplierText.date(float(receipt.at))+"\n"+str(receipt.get("journal_text",""))})
 for receipt in session.accounts.state.supplier.receipts.values():
  result.append({"at":float(receipt.at),"id":"supply:"+str(receipt.id),"text":str(receipt.id)+" · "+SupplierText.date(float(receipt.at))+"\n"+str(receipt.journal_text)})
 result.sort_custom(func(a,b):return a.id>b.id if a.at==b.at else a.at>b.at)
 return result
static func validate_layout(bundle: Dictionary) -> ActionResult:
 var ui: Dictionary=bundle.get("ui",{})
 if not ui.has("notebook_layout"):return ActionResult.success()
 var rules: Variant=ui.notebook_layout
 if not rules is Dictionary or not ContentValidation.integer(rules.get("history_page_size")) or not ContentValidation.bounded(rules.history_page_size,10,100) or not rules.get("note_refs") is Dictionary:return ContentValidation.fail("ui.notebook_layout")
 for fact in rules.note_refs:
  var ref: Variant=rules.note_refs[fact]
  if not fact in bundle.get("social",{}).get("facts",[]) or not ref is String:return ContentValidation.fail("ui.notebook_layout.note_refs")
  for catalog in ["locale_ar","locale_en"]:
   if not bundle.get(catalog,{}).get("messages",{}).has(ref):return ContentValidation.fail("ui.notebook_layout.note_refs")
 for stage in bundle.get("social_life",{}).get("relationships",{}).get("stages",[]):
  if not stage is Dictionary:return ContentValidation.fail("social_life.relationships.stages")
  if not stage.has("text_ref"):continue
  if not stage.text_ref is String:return ContentValidation.fail("social_life.relationships.stages.text_ref")
  for catalog in ["locale_ar","locale_en"]:
   if not bundle.get(catalog,{}).get("messages",{}).has(stage.text_ref):return ContentValidation.fail("social_life.relationships.stages.text_ref")
 var social_life: Dictionary=bundle.get("social_life",{})
 var romance_stages: Variant=social_life.get("relationships",{}).get("romance_stages",social_life.get("romance_stages"))
 if romance_stages!=null:
  if not romance_stages is Array or romance_stages.is_empty():return ContentValidation.fail("social_life.relationships.romance_stages")
  var previous_at := -1.0
  for stage in romance_stages:
   if not stage is Dictionary or not ContentValidation.bounded(stage.get("at"),0,100) or float(stage.at)<=previous_at or not stage.get("label") is String:return ContentValidation.fail("social_life.relationships.romance_stages")
   previous_at=float(stage.at)
   if not stage.has("text_ref") or str(stage.text_ref).is_empty():continue
   if not stage.text_ref is String:return ContentValidation.fail("social_life.relationships.romance_stages.text_ref")
   for catalog in ["locale_ar","locale_en"]:
    if not bundle.get(catalog,{}).get("messages",{}).has(stage.text_ref):return ContentValidation.fail("social_life.relationships.romance_stages.text_ref")
 return ActionResult.success()
