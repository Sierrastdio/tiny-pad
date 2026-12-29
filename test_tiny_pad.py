# tiny_pad.exe 동작 검증: python test_tiny_pad.py  (창이 잠깐 떴다가 닫힘)
import atexit, ctypes as C, os, subprocess, sys, tempfile, time
from ctypes import wintypes as W
sys.stdout.reconfigure(encoding="utf-8")
u=C.WinDLL("user32"); k=C.WinDLL("kernel32"); H=W.HWND
def sig(f,r,*a): f.restype=r; f.argtypes=a
sig(u.FindWindowExW,H,H,H,W.LPCWSTR,W.LPCWSTR)
sig(u.SendMessageW,C.c_ssize_t,H,W.UINT,C.c_size_t,C.c_void_p)
sig(u.PostMessageW,W.BOOL,H,W.UINT,C.c_size_t,C.c_ssize_t)
sig(u.GetWindowThreadProcessId,W.DWORD,H,C.POINTER(W.DWORD))
sig(u.IsWindowVisible,W.BOOL,H); sig(u.GetMenu,W.HMENU,H)
sig(u.GetMenuStringW,C.c_int,W.HMENU,W.UINT,W.LPWSTR,C.c_int,W.UINT)
sig(u.GetClassNameW,C.c_int,H,W.LPWSTR,C.c_int)
sig(u.GetClipboardData,W.HANDLE,W.UINT); sig(u.SetClipboardData,W.HANDLE,W.UINT,W.HANDLE)
sig(k.GlobalLock,C.c_void_p,W.HANDLE); sig(k.GlobalUnlock,W.BOOL,W.HANDLE); sig(k.GlobalAlloc,W.HANDLE,W.UINT,C.c_size_t)
ENUM=C.WINFUNCTYPE(W.BOOL,H,W.LPARAM); sig(u.EnumChildWindows,W.BOOL,H,ENUM,W.LPARAM)

exe=os.path.join(os.path.dirname(os.path.abspath(__file__)),"tiny_pad.exe")
def top(cls,pid):
    w=None
    while (w:=u.FindWindowExW(None,w,cls,None)):
        d=W.DWORD(); u.GetWindowThreadProcessId(w,C.byref(d))
        if d.value==pid and u.IsWindowVisible(w): return w
def wait(f,t=4):
    end=time.time()+t
    while time.time()<end:
        if (r:=f()): return r
        time.sleep(.05)
    raise AssertionError("시간 초과")
def get(w):
    n=u.SendMessageW(w,0xE,0,None)+1; b=C.create_unicode_buffer(n); u.SendMessageW(w,0xD,n,b); return b.value
def children(w):
    r=[]; u.EnumChildWindows(w,ENUM(lambda c,_:r.append(c) or True),0); return r
def cls(w): b=C.create_unicode_buffer(64); u.GetClassNameW(w,b,64); return b.value
def ok(name,cond,info=""):
    if callable(cond):  # PC가 바쁘면 늦게 반영되므로 최대 5초까지 기다린다
        t0=time.time(); f=cond
        def once():
            try: return f()
            except OSError: return False
        while not (cond:=once()) and time.time()-t0<5: time.sleep(.05)
        if time.time()-t0>.3: name+=" [%.1f초]"%(time.time()-t0)
    if callable(info): info=info()
    print("OK  " if cond else "FAIL",name,info if not cond else "")
    if not cond: p.kill(); sys.exit(1)

p=subprocess.Popen([exe]); atexit.register(lambda:p.poll() is None and p.kill())
h=wait(lambda:top("TinyAsmPadClass",p.pid)); e=u.FindWindowExW(h,None,"EDIT",None)
cmd=lambda i:u.PostMessageW(h,0x111,i,0)
dlg=lambda:wait(lambda:top("#32770",p.pid))
gone=lambda:wait(lambda:not top("#32770",p.pid))
def type_(s):
    for c in s: u.SendMessageW(e,0x102,ord(c),None)
def pick(i,path):
    cmd(i); d=dlg()
    f=wait(lambda:[c for c in children(d) if cls(c)=="Edit" and u.IsWindowVisible(c)]); time.sleep(.5)
    u.SendMessageW(f[0],0xC,0,C.c_wchar_p(path)); u.PostMessageW(d,0x111,1,0)
def press(i): d=dlg(); u.PostMessageW(d,0x111,i,0); gone()

b=C.create_unicode_buffer(99); u.GetMenuStringW(u.GetMenu(h),103,b,99,0); sig(u.GetMenuState,W.UINT,W.HMENU,W.UINT,W.UINT); sig(u.GetWindowRect,W.BOOL,H,C.POINTER(W.RECT)); sig(u.ScreenToClient,W.BOOL,H,C.POINTER(W.POINT))
def num():
    r=W.RECT(); u.GetWindowRect(e,C.byref(r)); q=W.POINT(r.left,r.top); u.ScreenToClient(h,C.byref(q)); return q.x>0, bool(u.GetMenuState(u.GetMenu(h),111,0)&8)
def toggle(): u.SendMessageW(h,0x111,111,None); return num()
ok("줄 번호 켜기/끄기 (칸, 메뉴 체크)",(num(),toggle(),toggle())==((True,True),(False,False),(True,True)))
ok("메뉴 한글",b.value=="저장(&S)\tCtrl+S",repr(b.value))
with tempfile.TemporaryDirectory() as t:
    t=os.path.realpath(t).replace("/","\\"); f=lambda n:t+"\\"+n
    rd=lambda n:open(f(n),"rb").read()
    def wr(n,d): open(f(n),"wb").write(d)
    type_("한글 저장\rabc")
    t0=time.time(); pick(103,f("새 문서")); wait(lambda:os.path.exists(f("새 문서.txt")) and get(h).endswith("새 문서.txt"),8); print("    저장까지 %.1f초"%(time.time()-t0))
    ok("새 문서 저장 (.txt 자동, UTF-8)",rd("새 문서.txt")=="한글 저장\r\nabc".encode(),os.listdir(t))
    ok("제목에 파일 경로",get(h).endswith("새 문서.txt"),get(h))
    type_("!"); cmd(103); time.sleep(.3)
    ok("Ctrl+S 명령은 바로 덮어씀",lambda:rd("새 문서.txt")=="!한글 저장\r\nabc".encode() or rd("새 문서.txt")=="한글 저장\r\nabc!".encode(),rd("새 문서.txt"))
    for n,d,x in [("utf8.txt","가나\n다\r\n라\r마".encode(),"가나\r\n다\r\n라\r\n마"),("bom.txt",b"\xef\xbb\xbf"+"가😀".encode(),"가😀"),
                  ("cp949.txt","옛날 한글".encode("cp949"),"옛날 한글"),("utf16.txt",b"\xff\xfe"+"유니코드".encode("utf-16-le"),"유니코드"),("empty.txt",b"","")]:
        wr(n,d); pick(102,f(n)); gone(); time.sleep(.2); ok("열기 "+n,lambda:get(e)==x and get(h).endswith(n),lambda:repr(get(e)))
    cmd(103); time.sleep(.3); ok("빈 파일 저장",lambda:rd("empty.txt")==b"")
    big="가나다라마바사 1234\r\n"*100000; wr("big.txt",big.encode()); pick(102,f("big.txt")); gone(); time.sleep(.5)
    ok("큰 파일 열기 (약 2.8MB)",lambda:get(e)==big); cmd(103); time.sleep(.5); ok("큰 파일 저장",lambda:rd("big.txt")==big.encode())
    wr("bin.dat",b"abc\0def"); pick(102,f("bin.dat")); time.sleep(1.5); press(2)
    ok("바이너리는 거부하고 기존 문서 유지",get(e)==big and get(h).endswith("big.txt"))
    os.chmod(f("cp949.txt"),0o444); pick(102,f("cp949.txt")); gone(); time.sleep(.2); type_("x"); cmd(103); time.sleep(.3); press(2)
    ok("읽기 전용 저장 실패 알림, 내용 유지",lambda:rd("cp949.txt")=="옛날 한글".encode("cp949") and "x" in get(e)); os.chmod(f("cp949.txt"),0o666)
    cmd(101); press(2); ok("새로 만들기 > 취소",  "x" in get(e))
    cmd(101); press(7); time.sleep(.2); ok("새로 만들기 > 아니요",lambda:get(e)=="" and get(h)=="Tiny ASM Pad (x64)")
    fm=[]; u.OpenClipboard(None); n=0
    while (n:=u.EnumClipboardFormats(n)): fm.append(n)
    old=None
    if 13 in fm: m=u.GetClipboardData(13); old=C.wstring_at(k.GlobalLock(m)); k.GlobalUnlock(m)
    u.CloseClipboard()
    if set(fm)<={1,7,13,16}:
        type_("복사"); cmd(106); time.sleep(.2); cmd(0x301); cmd(0x302); cmd(0x302); time.sleep(.3); ok("모두 선택·복사·붙여넣기",get(e)=="복사복사",get(e))
        cmd(0x304); time.sleep(.2); ok("실행 취소",get(e)!="복사복사",get(e))
        cmd(106); cmd(0x300); time.sleep(.3); ok("잘라내기",get(e)=="",get(e))
        u.OpenClipboard(None); u.EmptyClipboard()
        if old is not None:
            s=C.create_unicode_buffer(old); m=k.GlobalAlloc(2,C.sizeof(s)); C.memmove(k.GlobalLock(m),s,C.sizeof(s)); k.GlobalUnlock(m); u.SetClipboardData(13,m)
        u.CloseClipboard()
    else: print("SKIP 복사·붙여넣기 (클립보드에 텍스트 외 내용이 있어 건드리지 않음)")
    type_("Z"); u.PostMessageW(h,0x10,0,0); press(2); ok("닫기 > 취소하면 유지",p.poll() is None)
    u.PostMessageW(h,0x10,0,0); d=dlg(); u.PostMessageW(d,0x111,7,0); ok("닫기 > 아니요, 정상 종료",p.wait(5)==0)
print("모두 통과")
