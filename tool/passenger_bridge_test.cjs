const {test} = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {runInNewContext} = require('node:vm');
const source = readFileSync('lib/passenger_bridge.dart', 'utf8').match(/r'''([\s\S]*?)'''/)[1];

function fixture({edit = false, empty = false, headers = ['Name', 'Date of Birth', 'Gender']} = {}) {
  const control = {textContent:'Edit', title:'', className:'', getAttribute:()=>null, querySelector:()=>null, setAttribute(){}};
  const cells = ['Sample Passenger', '05/04/1999', 'Male'].map(textContent => ({
    tagName:'TD',textContent,cloneNode(){return {textContent,querySelectorAll:()=>[]};},
  }));
  const row = {children:cells,querySelector:()=>null,setAttribute(){},querySelectorAll:()=>edit?[control]:[]};
  const table = {querySelector:()=>null, querySelectorAll(selector){
    if(selector==='thead th') return headers.map(textContent=>({textContent}));
    if(selector==='tbody > tr') return empty?[]:[row];
    return [];
  }};
  const window = {};
  const result = JSON.parse(runInNewContext(source,{document:{querySelectorAll:()=>[table]},window}));
  return {result,window};
}

test('passenger rows load even without recognizable edit buttons or visibility APIs',()=>{
  const {result} = fixture();
  assert.equal(result.length,1);
  assert.equal(result[0].details[0].value,'Sample Passenger');
  assert.equal(result[0].editable,false);
});
test('edit actions remain connected to the extracted passenger',()=>{
  const {result,window}=fixture({edit:true});
  assert.equal(result[0].editable,true);
  assert.equal(window.busBookPassengers[0].signature,result[0].signature);
});
test('an empty master list is distinct from an unrecognized page',()=>{
  assert.equal(fixture({empty:true}).result.length,0);
  assert.equal(fixture({headers:['Ticket No','From','To']}).result,null);
});
