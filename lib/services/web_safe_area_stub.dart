// 휴대폰·태블릿 앱: 안전 영역은 Flutter가 MediaQuery.padding 으로 직접 준다.
import 'package:flutter/widgets.dart';

EdgeInsets readWebSafeArea() => EdgeInsets.zero;

/// 화면 크기·방향이 바뀌면 [onChange]를 부른다. 돌려받은 함수로 그만 듣는다.
VoidCallback watchWebSafeArea(VoidCallback onChange) => () {};
