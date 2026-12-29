# Tiny Pad

**순수 x64 어셈블리로 만든 11KB 윈도우 메모장.**

An 11 KB Windows notepad written in pure x64 assembly. No C runtime, no framework, just Win32.

![Tiny Pad](screenshot.png)

## 초미니멀

- **11,776바이트** — 실행 파일 하나가 전부. 설치도, 설정 파일도 없습니다.
- **100% 어셈블리** — 프로그램 코드는 [`tiny_pad.S`](tiny_pad.S) 한 파일. 메뉴와 문구만 리소스 파일에 있습니다.
- **런타임 0** — C 표준 라이브러리조차 없이 Win32 API를 직접 호출합니다.

## 그래도 메모장

- 새로 만들기, 열기, 저장, 다른 이름으로 저장
- 실행 취소, 잘라내기, 복사, 붙여넣기, 모두 선택
- 줄 번호(`Ctrl+L`로 켜고 끄기), 현재 줄·열, 전체 줄 수 표시
- `Ctrl`+스크롤 또는 `Ctrl` `+` / `-` / `0`으로 글자 크기 조절, 글꼴 선택
- 저장하지 않고 닫으면 확인
- UTF-8, UTF-16 LE(BOM), 시스템 코드페이지(한국어 윈도우는 CP949) 파일 열기

저장은 항상 UTF-8 + CRLF입니다. 64MB가 넘거나 텍스트가 아닌 파일은 열지 않습니다.

## 다운로드

[Releases](../../releases/latest)에서 `tiny_pad.exe`를 받아 실행하세요. 64비트 윈도우용입니다.
코드 서명이 없어 SmartScreen 경고가 뜰 수 있습니다.

## 빌드

[MSYS2](https://www.msys2.org/)의 MinGW-w64 gcc가 필요합니다.

```sh
sh build.sh
python test_tiny_pad.py   # 동작 점검 (선택)
```
