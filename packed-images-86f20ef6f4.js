// Used by the compact static export. Each record points at the original image bytes.
const packedArt=(()=>{
  const indexPages={"0":"index-aa3d19d61e5e.json","1":"index-85b0a7def0d6.json","2":"index-1f6afcd2dde8.json","3":"index-a6aedcdf0736.json","4":"index-96564d8057fe.json","5":"index-4d5e9e0dc67a.json","6":"index-b84815dbc436.json","7":"index-6eaafdd061a0.json","8":"index-1a227391c7c5.json","9":"index-761883d9df83.json","10":"index-5b204e76c856.json","11":"index-f698228c6cd3.json","12":"index-3261eac6f871.json","13":"index-7b6def9dc752.json","14":"index-efbfe2416df5.json","15":"index-58d418c17462.json","16":"index-caf83c411080.json","156":"index-b4bb26974b22.json","157":"index-818baf797e63.json","158":"index-7f34ed690460.json","159":"index-c44f7a2a9c9b.json","160":"index-067a74af26be.json","161":"index-68b5a3c75f22.json"};
  const indexes=new Map(),loadingIndexes=new Map();
  const pending=new Map(),images=new Map(),wholePacks=new Map(),loadingPacks=new Map(),interrupted=new Map();
  let pageRequests=new AbortController();
  function stopRequests(){
    pageRequests.abort();
    pending.clear();
    loadingPacks.clear();
    loadingIndexes.clear();
  }
  function resumeRequests(){
    if(!pageRequests.signal.aborted)return;
    pageRequests=new AbortController();
    for(const [img,source] of interrupted)if(img.dataset.asset===source)setImage(img,source);
    interrupted.clear();
  }
  // WebKit cancels active downloads as early as beforeunload, before firing pagehide.
  window.addEventListener('beforeunload',stopRequests);
  window.addEventListener('pagehide',stopRequests);
  window.addEventListener('pageshow',resumeRequests);
  window.addEventListener('pointerdown',resumeRequests);
  window.addEventListener('keydown',resumeRequests);
  function remember(map,key,value,limit){
    map.delete(key);map.set(key,value);
    if(map.size>limit)map.delete(map.keys().next().value);
    return value;
  }
  async function imageRecord(source,signal){
    const number=/(\d+)\.(?:png|webp)$/.exec(source)?.[1];
    const name=indexPages[Math.floor(Number(number)/64)];
    if(!name)throw Error('图片未收录');
    let table=indexes.get(name);
    if(!table){
      let task=loadingIndexes.get(name);
      if(!task){
        task=fetch('media/'+name,{signal}).then(response=>{
          if(!response.ok)throw Error('图片目录加载失败 '+response.status);
          return response.json();
        }).then(page=>remember(indexes,name,page,32))
          .finally(()=>{if(loadingIndexes.get(name)===task)loadingIndexes.delete(name);});
        loadingIndexes.set(name,task);
      }
      table=await task;
    }
    const record=table.files[source];
    if(!record)throw Error('图片未收录');
    return [table.chunks[record[0]],record[1],record[2]];
  }
  function wholePack(name,signal,response){
    const existing=wholePacks.get(name)||loadingPacks.get(name);
    if(existing){
      response?.body?.cancel().catch(()=>{});
      return existing;
    }
    async function read(){
      const full=response||await fetch('media/'+name,{signal});
      if(full.status!==200)throw Error('图片包加载失败 '+full.status);
      return remember(wholePacks,name,await full.blob(),12);
    }
    const task=read().finally(()=>{if(loadingPacks.get(name)===task)loadingPacks.delete(name);});
    loadingPacks.set(name,task);return task;
  }
  function imageBytes(source,signal){
    if(images.has(source))return remember(images,source,images.get(source),72);
    if(pending.has(source))return pending.get(source);
    const mime=source.endsWith('.png')?'image/png':'image/webp';
    async function read(){
      const [name,start,size]=await imageRecord(source,signal),end=start+size-1;
      function select(pack){
        if(pack.size<=end)throw Error('图片包不完整');
        return pack.slice(start,end+1,mime);
      }
      const available=wholePacks.get(name)||loadingPacks.get(name);
      if(available)return select(await available);
      const response=await fetch('media/'+name,{signal,headers:{Range:'bytes='+start+'-'+end}});
      if(response.status===206){
        const bounds=(response.headers.get('Content-Range')||'').match(/^bytes (\d+)-(\d+)\/(?:\d+|\*)$/i);
        if(bounds&&Number(bounds[1])===start&&Number(bounds[2])===end){
          const bytes=await response.blob();
          if(bytes.size===size)return bytes.slice(0,size,mime);
        }
      }
      if(response.status===200)return select(await wholePack(name,signal,response));
      if(!response.bodyUsed)await response.body?.cancel();
      return select(await wholePack(name,signal));
    }
    const request=read().then(bytes=>remember(images,source,bytes,72))
      .finally(()=>{if(pending.get(source)===request)pending.delete(source);});
    pending.set(source,request);return request;
  }
  async function setImage(img,source){
    img.dataset.asset=source;
    const signal=pageRequests.signal;
    if(signal.aborted){interrupted.set(img,source);return;}
    try{
      const bytes=await imageBytes(source,signal);
      if(img.dataset.asset!==source)return;
      const url=URL.createObjectURL(bytes);
      const release=()=>{img.removeEventListener('load',release);img.removeEventListener('error',release);URL.revokeObjectURL(url);};
      img.addEventListener('load',release);img.addEventListener('error',release);img.src=url;
    }catch{
      if(img.dataset.asset!==source)return;
      if(!signal.aborted){img.dispatchEvent(new Event('error'));return;}
      if(pageRequests.signal.aborted)interrupted.set(img,source);
      else return setImage(img,source);
    }
  }
  function hydrate(node){
    if(node.nodeType!==1)return;
    const imgs=node.matches('img[data-packed-src]')?[node]:node.querySelectorAll('img[data-packed-src]');
    for(const img of imgs){const source=img.dataset.packedSrc;delete img.dataset.packedSrc;setImage(img,source);}
  }
  new MutationObserver(changes=>{for(const change of changes)for(const node of change.addedNodes)hydrate(node);}).observe(document.body,{subtree:true,childList:true});
  return {setImage};
})();
