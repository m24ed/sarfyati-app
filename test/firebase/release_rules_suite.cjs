const cp=require('child_process');
for(const test of ['ledger_source','ledger_rules','deletion_lock','financial_safety','membership_security','immutable_references','move_expense_rules','notes_rules','planner_rules','shared_savings_rules']) {
 const r=cp.spawnSync(process.execPath,['test/firebase/'+test+'.test.cjs'],{stdio:'inherit'});
 if(r.status!==0)process.exit(r.status||1);
}
