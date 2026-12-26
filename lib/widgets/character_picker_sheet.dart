import 'package:flutter/material.dart';

import '../models/character.dart';
import '../models/player_slot.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'racer_art.dart';

/// 캐릭터/닉네임 선택 결과
class SlotEditResult {
  final String? characterId; // null → 자리 비우기
  final String nickname;
  final bool isBot;

  const SlotEditResult({this.characterId, required this.nickname, required this.isBot});
}

/// 대기실 슬롯 편집 시트 (8인 캐릭터 카드 + 닉네임 입력 + 봇 여부)
Future<SlotEditResult?> showCharacterPickerSheet(
  BuildContext context, {
  required PlayerSlot slot,
  required String defaultNickname,
}) {
  return showModalBottomSheet<SlotEditResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (BuildContext ctx) {
      return _CharacterPickerSheet(slot: slot, defaultNickname: defaultNickname);
    },
  );
}

class _CharacterPickerSheet extends StatefulWidget {
  final PlayerSlot slot;
  final String defaultNickname;

  const _CharacterPickerSheet({required this.slot, required this.defaultNickname});

  @override
  State<_CharacterPickerSheet> createState() => _CharacterPickerSheetState();
}

class _CharacterPickerSheetState extends State<_CharacterPickerSheet> {
  String? _selectedId;
  late final TextEditingController _nickCtrl;
  late bool _isBot;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.slot.characterId;
    _isBot = widget.slot.isBot;
    final String initialNick = widget.slot.nickname.isNotEmpty
        ? widget.slot.nickname
        : (_selectedId == null ? widget.defaultNickname : '');
    _nickCtrl = TextEditingController(text: initialNick);
  }

  @override
  void dispose() {
    _nickCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    final String? id = _selectedId;
    final String nick = _nickCtrl.text.trim();
    Navigator.of(context).pop(SlotEditResult(
      characterId: id,
      nickname: id == null ? '' : (nick.isEmpty ? RacerCharacter.byId(id)!.name : nick),
      isBot: id != null && _isBot,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final RacerCharacter? selected = RacerCharacter.byId(_selectedId);
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 10, 6),
              child: Row(
                children: <Widget>[
                  Text(
                    '자리 ${widget.slot.index + 1} — 캐릭터 선택',
                    style: const TextStyle(fontFamily: 'Jua', fontSize: 20, color: AppColors.ink),
                  ),
                  const Spacer(),
                  if (widget.slot.isFilled)
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop(
                          const SlotEditResult(characterId: null, nickname: '', isBot: false),
                        );
                      },
                      child: const Text('자리 비우기'),
                    ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Column(
                  children: <Widget>[
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 2.30,
                      children: RacerCharacter.all.map(_buildCharacterTile).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nickCtrl,
                      maxLength: 10,
                      decoration: const InputDecoration(
                        labelText: '닉네임 (비워두면 캐릭터 이름)',
                        counterText: '',
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        FilterChip(
                          selected: _isBot,
                          onSelected: _selectedId == null
                              ? null
                              : (bool v) => setState(() => _isBot = v),
                          avatar: const Icon(Icons.smart_toy_outlined, size: 18),
                          label: const Text('🤖 봇으로 플레이'),
                        ),
                        const Spacer(),
                        if (selected != null)
                          Text(
                            '필살기 ${selected.skillName}',
                            style: const TextStyle(fontFamily: 'Jua', fontSize: 12, color: AppColors.inkSoft),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: FilledButton(
                  onPressed: _selectedId == null ? null : _confirm,
                  child: Text(_selectedId == null ? '캐릭터를 선택하세요' : '이 캐릭터로 참가!'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCharacterTile(RacerCharacter c) {
    final bool selected = c.id == _selectedId;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        setState(() {
          _selectedId = c.id;
          if (_nickCtrl.text.trim().isEmpty) {
            _nickCtrl.text = c.name;
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Color.lerp(c.color, Colors.white, 0.82) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? c.color : Colors.black12,
            width: selected ? 2.5 : 1.2,
          ),
          boxShadow: <BoxShadow>[
            if (selected)
              BoxShadow(color: c.color.withOpacity(0.30), blurRadius: 8, offset: const Offset(0, 3)),
          ],
        ),
        child: Row(
          children: <Widget>[
            CharacterAvatar(character: c, size: 52, showEmoji: false),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(c.emoji, style: const TextStyle(fontSize: 12)),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Jua',
                            fontSize: 15,
                            height: 1.1,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${c.skillName} · ${c.weaknessName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Jua', fontSize: 10.5, height: 1.2, color: AppColors.inkSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// [사용 안 함] AuthService import 유지용 (프로필 기본 닉네임 편의 접근)
String defaultNicknameFromAuth() {
  return AuthServiceFactory.instance.currentUser?.nickname ?? '나';
}
