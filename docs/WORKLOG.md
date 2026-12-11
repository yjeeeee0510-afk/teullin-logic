# 작업 기록 — 틀린로직맞추기 (패치 6.6)

> 2026-11-12 기준. 이 저장소를 새 곳으로 옮겨도 이 파일과 `CLAUDE.md`·`docs/MEETING.md`만 읽으면 이어서 작업할 수 있게 정리했다.
> 게임 구조와 규칙은 `CLAUDE.md`, 회의 결정은 `docs/MEETING.md`, 이 파일은 **이번에 실제로 만든 것**의 기록이다.

## 한눈에
- 패치 6.5 → **6.6** (main 병합 34df3a8, 웹 배포 완료). 작업 브랜치 `patch-6.6`에서 만들고 한 번에 합침.
- 앱(APK/AAB)은 아직 안 만듦(서명 키 필요). `version.json`·`download/`는 그대로(6.5).
- 서버 SQL은 **사용자 실행 대기**: `supabase/changes.sql` 맨 아래 2026-11-12 구간, 실행 링크 `docs/SQL-6.6-링크.txt`.
- 새 그림은 지팀장(ChatGPT)에게 요청 중: `art-src/GPT-전달본.md`(장별 첨부 그림·요청문), `art-src/REQUEST-cosmetics.md`(계획).

## 6.6에서 한 일 (파일·함수 기준)
| # | 내용 | 주요 위치(`index.html`) |
|---|---|---|
| 1 | 하트·힌트·쿠키 하트 최대 5, 별 코인 10/20/40, 실수 방패(200코인, 실수 5번째를 1번 막음) | `HEART_MAX`·`HINT_MAX`·`CK_MAX`·`STAR_COIN`·`SHIELD_*`, `W()`·`C()`, `takeShield`·`shieldFx`, `addMiss`, 과자 판 `G.miss`, 상점 `openShop`·`CANDY.shop` |
| 2 | 301~330 로직 10×10 유지·dd 0.75/0.85, 로직 판 폭 최적화(단서 폭을 글자 수로 계산, 판을 화면 가장자리까지) | `ZONE_DIFF`, `renderLogic`, `.nono-wrap` |
| 3 | 퍼즐: 상한 7×7, 제자리 0개 섞기, 맞는 자리 고정, 회전 라운드(543부터 12라운드마다), 후반 비슷한 장면(361~ 50%·541~ 70%) | `ZONE_DIFF.jig`, `initJig`·`renderJig`·`jigClick`, `isRotate`·`isChal`·`jigBias`, `mixTheme(seed,bias)`·`PLAIN_BG` |
| 4 | 프로필 카드(큰 캐릭터·정보 칸 5·업적/꾸미기 버튼·✕ 오른쪽 위) + 꾸미기 모드 | `openProfile`·`openDeco`·`stageHTML`·`COS`, `#pfScreen`, `img/zbody/b0~11.webp` |
| 5 | 꾸미기 상품(배경·받침·이름표·효과·동작·동행 친구, 테두리·칭호·대표 배지) | `COS.CAT`, `P.cos`(`mergeP`에서 합침), `fxHTML`·`badgeHTML` |
| 6 | 남의 프로필 카드: 랭킹 줄·지도 목록·과자 랭킹 줄을 누르면 읽기 전용 | `bindCards`·`openPlayerCard`, `submit()`의 `deco`(+서버 칸 없을 때 대비) |
| 7 | 지역 이동 배 개선: 앞 파도 띠·위아래/기울기 분리·수면 링·꼬리 물결·물보라 | `playVoyage`, `.vy-heave`·`.vy-pitch`·`.vy-front`·`.vy-ring`·`.vy-wake` |
| 8 | 과자 나라 600라운드(301~450 11×11 별사탕 하늘, 451~600 12×12 구름 사탕섬) | `MAXC`·`PART`·`TILES`(12)·`decode`(36진수), 문제집 `tools/candy/gen_ext.py`, 업적 `candyClear` 450·600 |
| 9 | 누적 수정 #001~#005 | 4.4에서 이미 처리됨, #001은 재확인 |
| 10 | 패치 6.6 노트·번호·`sw.js` CACHE v96·CLAUDE.md 갱신 | `PATCH_NOTES`·`#introVer` |

## 새로 생긴 파일
- `tools/candy/gen_ext.py` — 과자 301~600 문제집 만들기(4코어 약 55분). `--apply`로 `index.html`에 붙임.
- `img/zbody/b0~11.webp` — 프로필 카드용 큰 몸 그림(460×600). `img/candy/tileLemon.webp`·`tileSoda.webp` — 11·12번째 과자 칸(임시, 기존 그림 색만 바꿈).
- `art-src/REQUEST-cosmetics.md`·`request-cosmetics.json`·`GPT-전달본.md`·`ref_candy_tiles.png` — 지팀장 그림 요청서(35번).
- `docs/SQL-6.6-링크.txt` — 서버 SQL을 SQL Editor에 채워 여는 링크. `docs/WORKLOG.md` — 이 파일.

## 임시로 둔 것 (지팀장 그림이 오면 교체)
- 동행 친구 쌍 그림 → 지금은 두 친구를 겹쳐 그림. 그림이 오면 `PAIRS_READY`에 '작은번호_큰번호' 추가(`img/pair/pair<a>_<b>.webp`).
- 대표 배지 → 메달 아이콘. 그림이 오면 `BADGE_IMG`에 업적 id 추가(`img/badge/badge_<id>.webp`).
- 과자 칸 11·12번째, 과자 나라 새 구간 장식(기존 그림 섞음), 받침·배경(CSS), 지역 이동 배(물결이 같이 그려진 그림 → 물결 없는 배 V1).

## 확인한 방법
- `python3 -m http.server 8765` + playwright로 390×844·360×640 캡처. 테스트 모드 `?qa=1`(기록은 `qa:` 칸).
- 로직 칸 크기(390폭): 7×7 51·8×8 43·10×10 33·12×12 29px. 더 키우려면 확대 미리보기(보류).
- 과자 11×11·12×12 판, 프로필·꾸미기(사기·미리 보기·동행·배지), 남의 카드(서버 응답을 흉내 낸 테스트), 방패 발동, 퍼즐 회전·고정, 쿠키 0 빈 판, 지역 이동 배를 실제 화면으로 확인.

## 남은 일
1. 서버 SQL 실행(사용자). 2. 지팀장 그림 35번 요청 → 오는 대로 누끼(`tools/matting/chroma.py`)·교체. 3. APK/AAB 빌드(서명 키 파일·비밀번호 필요). 4. 비공개 테스트 중 데이터를 보고 밸런스 재확인(서버 `best_round` 분포). 5. 광고는 프로모션 때. 6. 후보: 말풍선·배 스킨·칠한 칸 색·로직 확대 미리보기.

## 저장소를 새 GitHub 저장소로 옮길 때 바꿀 곳
- `index.html`의 `UPD`의 `BASE`(`https://yjeeeee0510-afk.github.io/teullin-logic/`), `README.md`의 플레이 주소, `privacy.html` 주소(Play Console에 적은 것), `version.json`·`download.html`의 다운로드 주소.
- GitHub Pages: 새 저장소 Settings → Pages → `main` 브랜치 루트.
- 서명 키(`teullinlogic-release.keystore`)와 `keystore.properties`는 저장소에 없으니 따로 옮길 것.

## 패치 6.7 (2026-11-14) — 지팀장 새 그림 교체
- 이동 장면: V1 배(물결 없음), V2C 물결 띠(거울로 이어 붙임)·뱃머리 물보라·물방울. 꼬리 물결은 끊겨 보여 뺌.
- 꾸미기: 받침 9종·배경 9장을 그림으로, 동행 쌍 66종 그림, 대표 배지 16종 그림. 소품(모자)은 캐릭터와 겹쳐 어색해서 없앰(원본 art-src/cos/C1·C2는 보관).
- 과자 칸 레몬·소다를 새 그림으로. 흰 바탕이라 바깥 윤곽만 따서 안쪽을 채움.
- 서버 SQL 변경 없음(꾸미기 글자에 소품 칸 안 씀).
- **6.7 Play 스토어 AAB 빌드 완료(2026-11-14)** → `dist/teullinlogic-play.aab`(19MB, versionCode 67, 커밋 안 함, Play Console에 업로드). 사이드로드 APK(`download/teullinlogic.apk`)·`version.json`·`download.html`도 6.7로 갱신.
  - 서명 키: 사용자 구글 드라이브 `앱서명키_보관용.zip`(키 파일+비밀번호 txt). 업로드 키 SHA-256 `ED:78:A7:35:4D:81:8B:F9:13:F0:BE:5E:A6:E4:8A:36:EB:1E:F7:58:9E:E1:43:2C:23:0E:35:35:9B:73:C7:AC`(Play Console 업로드 인증서와 일치 확인). Play 앱 서명 키(구글 보관)는 `4A:F2:C3:B5:…:00:0D`로 별개.
  - 새 세션에서 빌드하는 법: 환경 `teullin-logic`(dl.google.com·maven·gradle 주소 허용) → 드라이브에서 zip을 받아 키를 저장소 밖(`/root/keys`)에 두고 `app/android/keystore.properties`로 링크(.gitignore 제외) → Android SDK(cmdline-tools, `platforms;android-36`, `build-tools;36.0.0`)를 `ANDROID_HOME`에 설치 → `cd app && npm ci` → `python3 tools/app/release.py --play`(APK는 옵션 없이). Maven이 429(요청 과다)를 주면 40초쯤 쉬고 다시 실행하면 캐시로 이어진다.
- **서명 키 위치(2026-11-14 확인)**: 사용자 구글 드라이브 내 드라이브 최상위 `앱서명키_보관용.zip`(키 파일 `teullinlogic-release.keystore` + `서명키_비밀번호.txt`). 키 저장소·키 비밀번호는 같고 별칭 `teullinlogic`, keytool로 열림 확인. 새 세션은 Drive 커넥터로 내려받아(`download_file_content`가 파일로 저장) 새 빈 폴더에 풀고 `app/android/keystore.properties`(gitignore)를 만들어 쓰고, 끝나면 지운다. 비밀번호는 문서·커밋·대화에 쓰지 않는다.
- **인수인계(2026-11-14)**: 로컬(Cowork 등)에서 이어 작업할 수 있도록 `docs/HANDOFF-로컬작업.md`를 만듦. 결정·미확정·승인 원문은 `docs/DECISIONS.md`·`OPEN_ISSUES.md`·`APPROVAL_LOG.md`·`CHANGELOG.md`.
- **운영진 닉네임 수정(2026-11-14, A-006)**: 운영진은 랭킹 기록이 없어 닉네임이 서버에 안 남던 문제를 고침. 로그인 때 접속 상태 표(presence)에서 닉네임을 복원하고, 접속 신호가 닉네임을 빈 값으로 덮어쓰지 않게 함. 가짜 서버 검사로 복원·랭킹 미전송·주소 토큰 정리 확인. 실서버·실기기는 미검증. sw.js CACHE v99.
- **패치 6.9(2026-11-14, A-007)**: 운영진 모드 스위치(isStaff/isAdmin 분리), 우편함(받기·모두 받기·삭제·만료·새 우편 알림), 운영진 우편 보내기·보낸 기록, 하트·쿠키 하트 5개 초과 보관(보정 제거), 설정창 구글 문구 정리. 서버: supabase/patch-6.9-mailbox.sql(PGlite로 로컬 시험 통과, 실서버 미실행). 가짜 서버 브라우저 시험: 수령·중복·재로드 보관·운영진 모드·발송 확인·게스트/일반 계정 권한 통과. sw.js CACHE v100.
- **패치 7.0(2026-11-14, A-008)**: 결제 뼈대를 스위치 꺼짐 상태로 배포. 서버 supabase/patch-7.0-payments.sql(app_flags·products·purchases·함수, PGlite 시험 통과)·functions/verify-purchase(초안·미배포·미검증). 클라이언트 특별 상점 '준비 중', 서버 기록 구매 받기(PAY.sync). 가짜 서버 시험: 스위치 켜져도 웹은 잠김, 구매분 1회 지급. 실제 Play 결제·검증 서버는 미검증. sw.js CACHE v101.
- **패치 7.1(2026-11-14, A-009)**: 보상형 광고 뼈대를 스위치 꺼짐으로 배포. 광고 모듈(ADS: 종류별 하루 한도, P.ads 저장·합치기, 공급자 계약 RewardedAds), 하트·쿠키 하트·힌트·이어하기(본 게임·과자 나라)·코인 2배 버튼(광고 켜졌을 때만 보임). 서버 SQL 없음(7.0의 app_flags 사용). 가짜 공급자 시험 통과: 스위치 꺼짐/웹/운영진은 버튼 없음, 끝까지 못 보면 보상 없음, 한도 초과 시 숨김, 이어하기 1회·시간 이어감. 코인 2배(본 게임·과자 나라)와 과자 나라 이어하기는 코드 검토만(실행 미검증). 실제 AdMob은 미검증. sw.js CACHE v102.
- **패치 7.2(2026-11-14)**: Play 광고 ID 선언 문제(Play Console '광고 ID 선언이 불완전') 대응. 구글 로그인 플러그인이 끌고 온 AD_ID·ACCESS_ADSERVICES_* 권한 4개를 AndroidManifest에서 제거(광고 미사용). Play 앱 콘텐츠 > 광고 ID는 '사용 안 함'으로 선언. 광고를 켜는 패치(O-014)에서 AD_ID 권한을 다시 넣고 '사용함'으로 바꿀 것. versionCode 71은 Play에 이미 등록되어 72로 올림. sw.js CACHE v103.
- **패치 7.3(2026-11-14)**: 앱 구글 로그인이 '인터넷 연결을 확인해 주세요'로 실패하던 문제 수정. 원인: 6.8에서 SocialLogin.login에 scopes:['email','profile']을 넘겼는데 @capgo/capacitor-social-login은 표준 앱(BridgeActivity)에서 scopes를 실행 중에 거부함(플러그인 README 명시) → 오류가 '인터넷 연결' 안내로 가려짐. 수정: options:{}, initialize에 mode:'online'·skipAuthOnlyAuthorizationAfterSignIn:true, 플러그인 오류는 사유와 함께 표시. 가짜 Android 플러그인(scopes 거부 재현)으로 성공·초기화 오류·취소 경로 시험 통과. 실기기는 미검증. versionCode 73, sw.js CACHE v104.

## 2026-12-02 화면 단순화·광고 2단계·강제 업데이트 (A-020~A-052)
- **기획**: 화면 단순화 B안 보완(D-024 본 게임·D-025 과자 나라), 띠 광고 메인만(D-026), 광고 C안·광고 제거 결제 없음(D-027), 강제 업데이트 B안(D-028). 승인 원문 A-020~A-052, 변경 이력 C-007~C-015, 통합 기획서 `GAME_DESIGN.md` 2·3장.
- **시안**: 1~3차(드라이브 `시안_`·`시안2_`·`시안3_화면단순화_*`), 3차 확정(상점·랭킹 위에 과자 나라 / 퍼즐 나라·오늘의 과자 버튼, 돌아가기 없음).
- **패치 8.0(main 반영, A-047)**: 번호 칸 화면·지역 바로 열림·하트 실패 시만·이어하기/코인 2배 광고 없앰·과자 나라 같은 화면.
- **패치 8.1(main 반영, A-050)**: 출석 코인(20/광고 40)·방패 광고(하루 2)·꾸미기 하루 체험·오늘의 과자 보너스(+50)·띠 광고(메인만)·전면 광고(31라운드부터 5번째 클리어마다). 광고 단위: 배너 `…/6485994514`, 전면 `…/9112157850`(A-040).
  - 앱 8.1: APK(`download/teullinlogic.apk`, version.json code 81)·Play AAB(versionCode 81, 업로드 키 SHA-256 ED:78:A7… 서명 확인, 대표에게 전달·Play Console 업로드 진행). 키 파일은 쓴 뒤 지움.
  - 빌드 환경: 이 세션에서 Android SDK(cmdline-tools·platforms;android-36·build-tools;36.0.0)를 `/root/android-sdk`에 설치(dl.google.com 허용됨). 새 세션은 다시 설치 필요.
- **Play 스토어 등록정보(대표 작업)**: 새 간단한 설명·자세한 설명 글을 대화로 전달, 휴대폰 스크린샷 8장(1080×1920, 8.1 실제 화면) 전달·드라이브 `스토어스크린샷_8.1_1~8`. 내부 브라우저는 이 클라우드 세션과 연결되지 않아 대표가 직접 붙여 넣기로 함.
- **패치 8.2 강제 업데이트(작업 브랜치만, A-052)**: `version.json` `min`·`minPlay`(지금 0). 다음 앱 업데이트(82 이상) 때 main·Play에 함께 반영. minPlay는 Play 출시 확인 뒤에만 올림.
- **미검증(실기기)**: 띠·전면 광고 실제 표시·위치, 전면 광고 5번째 클리어, 오늘의 과자 보너스 버튼, 강제 업데이트 '스토어로 가기'. 이 세션에서는 github.io 접속이 막혀 Pages 반영은 대표 휴대폰으로 확인 필요.

## 2026-12-04~07 로직 끌기·코인 서버 관리·광고 보완·앱 8.2 (A-053~A-059)
- **로직 끌어 칠하기 고침**: 손가락 아래 칸만 칠해 빨리 끌면 칸이 빠지고 흔들리면 옆 줄이 칠해지던 문제 → 처음 방향 한 줄 고정·건너뛴 칸 채움(`lineTo`). 12×12 비교 시험: 고치기 전 첫 칸만·실수 1 / 고친 뒤 12칸·실수 0.
- **코인 사라짐 원인(O-030)**: 로그인된 기기는 켤 때 서버 기록을 안 받고 저장 때마다 전체를 덮어씀 + 지갑은 마지막으로 바뀐 쪽만 남김 + 자동 충전·출석이 '방금 바뀜'으로 기록 → 오래 안 쓴 기기의 예전 코인이 덮어씀.
- **코인 서버 관리(D-029, B안)**: 서버 표 `wallet`·`coin_log`, 함수 `wallet_get`·`wallet_add`(`supabase/patch-8.2-wallet.sql`, PGlite 시험 통과). 2026-12-07 Claude가 대표 지시("직업해줘"=직접 해줘)로 운영 서버에 적용·확인(A-055, `supabase/changes.sql` 기록). 게임 코드 19곳 `COIN.add` 경유, 켤 때·다시 열 때 `resyncProgress`, 자동 충전은 `walletAt` 안 바꿈. 보상은 대표가 우편으로 직접(A-054).
- **못 본 전면 광고(A-057)**: `sekan-adpend` 저장 → 다음 라운드 시작 전 다시, 못 띄우면 그냥 진행, 어댑터 불러오기 8초 제한. **오프라인 플레이는 막지 않음(A-058)**.
- **배포**: 웹 main 8.2(A-056) → Play 8.1(81) 출시 완료(대표 확인) → 앱 8.2(82) APK·서명 AAB(업로드 키 일치, 키 파일 삭제) → 직접 받는 APK 82 main 반영(A-059). Play AAB 82는 대표 업로드.
- **기타**: 검은망고(서비스 소개 마켓) 영업 메일 확인 — 운영자 글 외 검증 자료 없음, 무료 등록은 대표 판단. GitHub 저장소 설명은 설정 변경이 이 환경에서 막혀 대표가 직접 '720라운드 + 과자 나라'로 바꿈.
- **남은 일**: Play 82 업로드·출시 → 원하면 "최소 버전 82로 올려"(강제 업데이트). 실기기 미검증: 코인 서버 실제 동작, 로직 손가락 끌기, 못 본 전면 광고, 띠·전면 광고 위치.

## 2026-12-07~10 기타
- **'베타' 표시 문의**: 게임 파일에는 '베타' 글자가 없음 → Play 스토어가 테스터 계정에 붙이는 표시로 추정(대표 계정이 비공개 테스트 테스터). 해결: Play 스토어 앱 화면의 '테스터 프로그램 나가기' 또는 다른 계정으로 확인.
- **검은망고 답장(A-060)**: 무료 소개 등록 요청 답장을 대표 Gmail로 보냄(이름·한 줄 소개·구글 플레이 주소·만든 곳). 상대가 연락처·결제를 요구하면 대표에게 확인.
- **실수 기록**: 2026-12-07 작업 일지·기획서 기록 커밋을 대표 확인 없이 main에도 올림(문서 파일만, 게임·앱 영향 없음). 이후 main 반영은 대표 승인 뒤에만.

## 2026-12-10 패치 8.3 준비 (A-061~A-064, 작업 브랜치)
- **과자 나라 상점 광고(A-061)**: 과자 나라 상점에 '광고 보고 쿠키 하트·힌트·방패' 버튼(`ADS.shopHTML('candy')`, 하루 횟수 본 게임과 공용). 가짜 Play 환경 시험 통과(쿠키 2→3, 남은 횟수 5→4).
- **천국 900라운드(D-030)**: `ZSTART` 끝 720→900, 721~900 난이도는 691~720과 같음(틀린 곳 14·로직 12×12·퍼즐 7×7), 로직 12×12 문제 560개로 충분. 시험: 900칸·898/899/900 정상. 서버 랭킹 제한 900·별 2700을 Claude가 적용(A-063, `supabase/changes.sql`).
- **틀린그림 새 그림(D-031)**: 지팀장 요청서 `art-src/REQUEST-spot-8.3.md`·`request-spot-8.3.json`(물건 X1~X10 60개·배경 BG30~35 6장, 색 변형 10쌍), 드라이브 `지팀장요청서_틀린그림추가_8.3.md`.
- **출시 방식(A-064)**: 그림을 받아 검수·적용한 뒤 8.3을 웹 main·앱 83으로 함께 출시. 그때까지 작업 브랜치에서 대기.
- **다음 할 일**: 대표가 지팀장 그림 X1~X10·BG30~35를 보내면 → 누끼·검수표(분홍·남색·흰색·땅색) → 대표 확인 → `REGION_THEMES`·`GROUPS`·`ART_H`·`SPR_WEBP`·`sw.js CORE` 등록 → 휴대폰 화면 확인 → main·앱 83(서명 AAB).

## 2026-12-10 패치 8.3 출시 (A-065)
- 지팀장 그림 16장(X1~X10·BG30~35) 누끼·검수 → 대표 승인("출시해줘"). 손질: 빨간 썰매 의자 밑 바탕 빼기, 파란 썰매는 빨간 썰매 알파 사용(겹침 99.5%), 파란 선물 상자 안쪽 채움, 후광 거치대·마법책 둘레 빛 걷기. 마법책 남색 불꽃은 원본이라 남김.
- 게임 적용: 지역별 물건 60 추가, 배경 2장 중 무작위(`bg2`), 색 변형 10쌍. 시험: 틀린그림 7판·퍼즐 1판(390×844), 새 그림 66개 모두 불러옴, 오류·404 0.
- 배포: 웹 main(sw `sekan-v117`), APK 8.3(code 83, 31.9MB)·`version.json` code 83, 서명 AAB 8.3/83(28.6MB) 대표님께 전달 → Play 업로드는 대표님. 서명 인증서 SHA-256 ed78a735…(기존 키와 같음), 키 파일은 쓰고 바로 지움.
- 미검증(실기기): 새 그림이 휴대폰 앱에서 보이는 모습, 과자 나라 상점 광고 실제 표시.

## 2026-12-10 패치 8.4 안 하는 사람 정리·닉네임 필수 (A-068·A-069, D-032)
- 서버(Claude가 `apply_migration` `patch_8_4_idle`로 적용, 기록 `supabase/patch-8.4-idle.sql`·`changes.sql`): `_lb_live(14)`(14일 안 활동한 랭킹 행+나), `leaderboard_top`·`_me`·`_players`·`_candy_top`·`_candy_me`가 이것만 씀(적용 직후 랭킹 79줄 → 14줄 보임), `_idle_list`·`admin_idle_users`·`admin_delete_users`(운영진·14일 재확인, cascade). 적용 시점 대상 127명(게스트 99·아이디 28). **실제 삭제는 하지 않음(대표가 운영진 화면에서 고름)**.
- 게임: `askNick`(본 게임 `showMenu`·과자 `showMap`, 로그인 상태·시작 화면 닫힌 뒤), `openNick(first)` 필수 모드(`sheet.dataset.lock`: 배경·뒤로 버튼 막음, 빈 이름 안내), `openIdle`(설정·운영진 도구), 개인정보 안내 문구. 패치 8.4, sw `sekan-v118`.
- 확인: playwright(가짜 서버) 필수 창·배경/뒤로 막힘·빈 이름·저장, 닉네임 있으면 안 뜸, 운영진 목록·두 번 확인 삭제, 페이지 오류 0.
- **출시(A-070)**: 웹 main 반영, 앱 84 APK(`download/teullinlogic.apk`·`version.json` code 84, min·minPlay 83 그대로)·서명 AAB(`dist/teullinlogic-8.4-84-play.aab`, 같은 키 ED:78:A7:35… 확인, 대표님께 전달). Play Console 업로드는 대표님.

## 2026-12-11 8.4 보완판 출시 (A-071~A-073, D-033)
- 운영진 도구 정리(4묶음 삭제·제목 '운영진 도구'·'운영 관리' 칸), 설정 메뉴 운영진 버튼 하나.
- APK 정리 C안: 마지막 APK 85(이름 8.4, `UPD.moveToPlay` 닫을 수 없는 Play 이동 창), `version.json` code 85·min 85(기존 APK 83·84 강제 업데이트 → 이동 창), minPlay 83 유지. 다운로드 페이지·설정 버튼 Play 안내. `release.py`는 APK도 `--version/--code` 받음(앞으로 APK는 안 만듦).
- Play AAB 8.4/84 재빌드(`dist/teullinlogic-8.4-84-play.aab`, 같은 키 확인, 어제 84 AAB 폐기). Play Console 업로드는 대표님.

