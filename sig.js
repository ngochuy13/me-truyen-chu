const crypto=require('crypto');
const KEY='aa4uCch7CR8KiBdQ';
const sign=(path)=>{
  const payload=JSON.stringify({app_id:'MeTruyenChu',time:Math.floor(Date.now()/1000),path});
  const c=crypto.createCipheriv('aes-128-cbc',Buffer.from(KEY),Buffer.from(KEY));
  return Buffer.concat([c.update(payload,'utf8'),c.final()]).toString('base64');
};
const qs='filter%5Bstate%5D=published&include=author%2Cgenres%2Ccreator&limit=5&page=1&sort=-new_chap_at';
const url='https://backend.metruyencv.com/api/books?'+qs;
fetch(url,{headers:{'accept':'application/json, text/plain, */*','x-app':'MeTruyenChu','x-signature':sign('/api/books'),'Referer':'https://metruyencv.com/'}})
 .then(async r=>{console.log('HTTP',r.status);const j=await r.json();
   console.log(JSON.stringify(j).slice(0,400));
   (j.data||[]).slice(0,5).forEach(b=>console.log('-',b.name,'|new_chap:',b.new_chap_at||b.new_chapter?.index));
 }).catch(e=>console.log('ERR',e.message));
