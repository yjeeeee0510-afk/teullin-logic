// 구글 플레이 판 전용 광고 어댑터 (PLAY=1 로 앱 파일을 만들 때만 index.html에 들어간다).
// index.html의 ADS가 부르는 window.Capacitor.Plugins.RewardedAds.show({kind}) → {rewarded:boolean} 를
// @capacitor-community/admob 의 보상형 광고로 이어 준다. 끝까지 봐서 보상 이벤트가 온 때만 rewarded:true.
(function(){
  var CFG=/*ADS_CONFIG*/null;
  var C=window.Capacitor;if(!C||!C.Plugins||!CFG)return;
  var inited=false,busy=false;
  // 이 앱은 번들러가 없어 플러그인의 JS가 안 불려서 Capacitor.Plugins.AdMob이 비어 있다(7.6 실기기 확인: '초기화' 단계 실패).
  // 그래서 registerPlugin('AdMob')으로 직접 등록해 쓴다(안드로이드에 AdMob 네이티브가 있으면 그대로 연결됨).
  var proxy=null;
  function admob(){
    var Cp=window.Capacitor;if(!Cp)return null;
    if(Cp.Plugins&&Cp.Plugins.AdMob)return Cp.Plugins.AdMob;
    if(proxy)return proxy;
    if(typeof Cp.registerPlugin==='function'){try{proxy=Cp.registerPlugin('AdMob')}catch(e){proxy=null}}
    return proxy;
  }
  function msg(e){try{if(!e)return '';if(typeof e==='string')return e.slice(0,80);var m=e.message||e.errorMessage||'';var c=(e.code!==undefined?e.code:(e.errorCode!==undefined?e.errorCode:''));return String(c!==''?(c+' '+m):m).slice(0,80)}catch(x){return ''}}
  function init(){
    var A=admob();if(!A)return Promise.reject(new Error('no AdMob'));
    if(inited)return Promise.resolve();
    return Promise.resolve(A.initialize({initializeForTesting:!!CFG.testing})).then(function(){inited=true});
  }
  function show(opt){
    var kind=(opt&&opt.kind)||'heart',id=CFG.rewarded[kind]||CFG.rewarded.heart;
    if(busy)return Promise.resolve({rewarded:false,error:'busy'});
    busy=true;
    return init().catch(function(e){busy=false;throw {stage:'초기화',msg:msg(e)}}).then(function(){
      var A=admob();
      return new Promise(function(resolve){
        var rewarded=false,done=false,subs=[],stage='준비';
        function finish(r,why,m){
          if(done)return;done=true;busy=false;
          subs.forEach(function(s){try{s.remove()}catch(e){}});
          resolve(r?{rewarded:true}:{rewarded:false,stage:why||stage,msg:m||''});
        }
        function on(ev,fn){return Promise.resolve(A.addListener(ev,fn)).then(function(h){if(h)subs.push(h)})}
        Promise.all([
          on('onRewardedVideoAdReward',function(){rewarded=true}),
          on('onRewardedVideoAdDismissed',function(){finish(rewarded,'시청 중단')}),
          on('onRewardedVideoAdFailedToLoad',function(e){finish(false,'불러오기',msg(e))}),
          on('onRewardedVideoAdFailedToShow',function(e){finish(false,'표시',msg(e))})
        ]).then(function(){
          stage='불러오기';return A.prepareRewardVideoAd({adId:id,isTesting:!!CFG.testing});
        }).then(function(){
          stage='표시';return A.showRewardVideoAd();
        }).catch(function(e){finish(false,stage,msg(e))});
        setTimeout(function(){finish(rewarded,'시간 초과')},180000);   // 3분 안에 안 끝나면 정리(보상은 받았을 때만)
      });
    }).catch(function(e){busy=false;return {rewarded:false,stage:(e&&e.stage)||'초기화',msg:(e&&e.msg)||msg(e)}});
  }
  C.Plugins.RewardedAds={show:show};
  // 8.1 띠 광고(메인 화면만): show()는 처음엔 showBanner, 다음부터 resumeBanner. 높이가 바뀌면 onSize(높이 px)를 부른다.
  var bannerUp=false,bannerBusy=false,sizeCb=null,sizeSub=false;
  function bannerShow(){
    if(!CFG.banner||bannerBusy)return Promise.resolve(false);bannerBusy=true;
    return init().then(function(){var A=admob();
      var sub=sizeSub?Promise.resolve():Promise.resolve(A.addListener('bannerAdSizeChanged',function(e){try{if(sizeCb)sizeCb((e&&e.height)|0)}catch(x){}})).then(function(){sizeSub=true});
      return sub.then(function(){
        if(bannerUp)return A.resumeBanner();
        return Promise.resolve(A.showBanner({adId:CFG.banner,adSize:'ADAPTIVE_BANNER',position:'BOTTOM_CENTER',margin:0,isTesting:!!CFG.testing})).then(function(){bannerUp=true});
      });
    }).then(function(){bannerBusy=false;return true},function(){bannerBusy=false;return false});
  }
  function bannerHide(){var A=admob();if(!A||!bannerUp)return Promise.resolve();return Promise.resolve(A.hideBanner()).then(function(){if(sizeCb)sizeCb(0)},function(){})}
  C.Plugins.BannerAds={show:bannerShow,hide:bannerHide,onSize:function(f){sizeCb=f}};
  // 8.1 전면 광고: 불러와서 보여 주고, 닫히거나 실패하면 끝(보상 없음). 1분 안에 안 끝나면 정리.
  var interBusy=false;
  function interShow(){
    if(!CFG.interstitial||interBusy)return Promise.resolve(false);interBusy=true;
    return init().then(function(){var A=admob();
      return new Promise(function(resolve){
        var done=false,subs=[];
        function finish(ok){if(done)return;done=true;interBusy=false;subs.forEach(function(x){try{x.remove()}catch(e){}});resolve(ok)}
        function on(ev,fn){return Promise.resolve(A.addListener(ev,fn)).then(function(h){if(h)subs.push(h)})}
        // 불러오기는 8초까지만 기다림(인터넷이 느리면 게임을 오래 막지 않게), 화면에 뜬 뒤에는 닫을 때까지(최대 2분)
        var tLoad=setTimeout(function(){finish(false)},8000),shown=false;
        Promise.all([on('interstitialAdDismissed',function(){finish(true)}),on('interstitialAdFailedToLoad',function(){finish(false)}),on('interstitialAdFailedToShow',function(){finish(false)})])
          .then(function(){return A.prepareInterstitial({adId:CFG.interstitial,isTesting:!!CFG.testing})})
          .then(function(){if(done)return;clearTimeout(tLoad);shown=true;setTimeout(function(){finish(false)},120000);return A.showInterstitial()})
          .catch(function(){finish(false)});
      });
    }).catch(function(){interBusy=false;return false});
  }
  C.Plugins.InterAds={show:interShow};
})();
