# 화면 돋보기 (Magnifier)

Windows에서 화면의 원하는 부분을 실시간으로 확대해서 보여주는 PowerShell/WinForms 돋보기(루페) 프로그램입니다. 드래그로 움직일 수 있는 직사각형 박스가 그 자리의 화면을 확대해서 보여줍니다.

`SetWindowDisplayAffinity(WDA_EXCLUDEFROMCAPTURE)`를 사용해 돋보기 창 자신을 화면 캡처에서 제외하므로, 확대 화면이 무한 반복되는 피드백 현상이 발생하지 않습니다 (Windows 10 2004+ / Windows 11).

## 실행

`돋보기 실행.bat`을 더블클릭하거나, 직접 실행:

```powershell
powershell -STA -ExecutionPolicy Bypass -File magnifier.ps1
```

## 조작법

| 동작 | 기능 |
|------|------|
| 박스를 마우스로 드래그 | 위치 이동 |
| 마우스 휠 | 확대 배율 +/− |
| Ctrl + 휠 | 박스 크기 조절 |
| 우클릭 | 메뉴 (배율 / 마우스 따라가기 / 부드럽게 / 종료) |
| 더블클릭 | 마우스 따라가기 모드 켜기/끄기 |

## 요구 사항

- Windows 10 (2004+) 또는 Windows 11
- PowerShell (Windows 기본 포함)
