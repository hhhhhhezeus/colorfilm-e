import SwiftUI

/// Shared backlit scale. Each tick and the live marker use the same geometry.
struct ExposureNeedleView: View {
    let value: Double
    let manual: Bool
    let selected: Bool
    let ink: Color
    let mark: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                GeometryReader { g in
                    let span = max(1, g.size.width - 20)
                    let needle = CGFloat(ExposureCalculator.clamp(value, -3, 3) + 3) / 6
                    ZStack(alignment: .topLeading) {
                        ForEach(0..<19, id: \.self) { tick in
                            let major = tick % 3 == 0
                            let x = 10 + span * CGFloat(tick) / 18
                            Rectangle().fill(ink.opacity(major ? 0.88 : 0.48))
                                .frame(width: tick == 9 ? 2 : 1, height: major ? 9 : 5)
                                .position(x: x, y: major ? 10 : 12)
                            if major {
                                Text(tick == 9 ? "0" : String(format: "%+d", (tick - 9) / 3))
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(ink.opacity(0.8))
                                    .position(x: x, y: 24)
                            }
                        }
                        RoundedRectangle(cornerRadius: 1)
                            .fill(mark).frame(width: 4, height: 15)
                            .position(x: 10 + span * needle, y: 9)
                            .animation(.interpolatingSpring(stiffness: 280, damping: 24), value: needle)
                    }
                }
                .frame(height: 32)
                Text(verbatim: manual ? "归零" : "EV")
                    .font(.system(size: 11, weight: .semibold))
                Text(verbatim: ExposureCalculator.formatEV(value, showPlus: true))
                    .font(.system(size: 17, weight: .semibold, design: .monospaced))
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.22), value: value)
                    .frame(minWidth: 43, alignment: .trailing)
            }
            .foregroundStyle(selected || abs(value) > 3 ? mark : ink)
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(manual ? "调整快门使曝光归零" : "调节曝光补偿")
        .accessibilityValue(ExposureCalculator.formatEV(value, showPlus: true) + " EV")
    }
}

struct MeterReadout: View {
    let reading: ExposureResult
    let target: DialTarget
    let daylight: Bool
    let live: Bool
    let compact: Bool
    let onSelect: (DialTarget) -> Void
    let isoUnlocked: Bool
    let onTapISO: () -> Void
    let onToggleISO: () -> Void
    private let ink = Color(hex: 0x1A1816)
    private let mark = Color(hex: 0xD94524)

    private var isAperturePriority: Bool { reading.mode != .shutterPriority }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                field(.aperture, "光圈", value: "ƒ/" + reading.aperture.label,
                      auto: !isAperturePriority, priority: isAperturePriority)
                separator
                field(.shutter, reading.isReciprocityActive ? "倒易修正" : "快门",
                      value: reading.isReciprocityActive ? reading.compensatedShutterLabel : reading.shutter.label,
                      auto: isAperturePriority, priority: !isAperturePriority)
                separator
                fixedISOField
            }
            .frame(height: compact ? 57 : 70)
            Rectangle().fill(ink.opacity(0.22)).frame(height: 0.5)
            ExposureNeedleView(value: reading.needleEV, manual: false,
                               selected: target == .evComp, ink: ink, mark: mark) { onSelect(.evComp) }
        }
        .padding(.horizontal, 12).padding(.top, 3)
        .background {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(LinearGradient(colors: daylight ? [.white, Color(hex: 0xF8FAFD)] : [Color(hex: 0xF5EFE0), Color(hex: 0xE8E0CC)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.16), lineWidth: 1)
                }
        }
        .padding(.horizontal, 13)
    }

    private var separator: some View {
        Rectangle().fill(ink.opacity(0.2)).frame(width: 0.5, height: compact ? 36 : 44)
    }

    private var fixedISOField: some View {
        VStack(spacing: 2) {
            HStack(spacing: 3) {
                Image(systemName: isoUnlocked ? "lock.open.fill" : "lock.fill")
                    .font(.system(size: 9, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                Text(isoUnlocked ? "ISO 手动" : "ISO 固定")
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(isoUnlocked ? mark : ink.opacity(0.68))
            Text(verbatim: String(reading.iso))
                .font(.system(size: compact ? 25 : 30, weight: .semibold))
                .monospacedDigit().tracking(-0.8)
                .contentTransition(.numericText())
                .animation(.smooth(duration: 0.18), value: reading.iso)
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(height: compact ? 31 : 39)
                .foregroundStyle(target == .iso ? mark : ink)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(LongPressGesture(minimumDuration: 0.48).onEnded { _ in onToggleISO() }
            .exclusively(before: TapGesture().onEnded { onTapISO() }))
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("ISO \(reading.iso)，" + (isoUnlocked ? "手动" : "固定"))
        .accessibilityHint(isoUnlocked ? "轻点调节，长按恢复胶片感光度" : "轻点选胶片，长按解锁")
        .accessibilityAction { onTapISO() }
        .accessibilityAction(named: Text(isoUnlocked ? "恢复胶片感光度" : "解锁 ISO")) { onToggleISO() }
    }

    private func field(_ field: DialTarget, _ title: String, value: String, auto: Bool, priority: Bool) -> some View {
        let active = target == field
        let showValue = live || !auto
        return Button { onSelect(field) } label: {
            VStack(spacing: 2) {
                HStack(spacing: 4) {
                    if active { Circle().fill(mark).frame(width: 6, height: 6) }
                    Text(title)
                    if priority {
                        Text("优先")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(active ? mark : ink.opacity(0.72))
                    } else if auto {
                        Text("自动")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(ink.opacity(0.56))
                    }
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(active ? mark : ink.opacity(0.78))
                Text(verbatim: showValue ? value : "—")
                    .font(.system(size: compact ? 27 : 33, weight: .semibold))
                    .monospacedDigit().tracking(-0.8)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.20), value: value)
                    .lineLimit(1).minimumScaleFactor(0.56)
                    .frame(height: compact ? 31 : 39)
                    .foregroundStyle(active ? mark : ink)
            }
            .lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
        .accessibilityValue(showValue ? value + (auto ? "，自动" : "") : "等待测光")
        .accessibilityHint(auto ? "切换至" + title + "优先" : "用下方刻度调节")
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}
