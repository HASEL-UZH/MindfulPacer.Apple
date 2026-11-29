//
//  AppleWatchConnectionView.swift
//  iOS
//
//  Created by Grigor Dochev on 10.09.2024.
//

import SwiftUI

// MARK: - Bundle+Ext

extension Bundle {
    var isTestFlight: Bool {
        #if DEBUG
        return false
        #else
        return appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }
}

// MARK: - AppleWatchConnectionView

extension OnboardingView {
    struct AppleWatchConnectionView: View {
        
        // MARK: Properties
        
        @Bindable var viewModel: OnboardingViewModel
        @State private var showReturnToAppInfoSheet: Bool = false
        
        // MARK: Body
        
        var body: some View {
            OnboardingPage(
                viewModel: viewModel,
                title: String(localized: "Connect to Your Apple Watch"),
                systemImage: "applewatch"
            ) {
                Text("When pairing MindfulPacer with your Apple Watch, you can visualize your biometric data (including heart rate and steps) and receive reminders on your watch to reflect at times defined by you.")
                    .foregroundStyle(Color.secondary)
                VStack(spacing: 12) {
                    if Bundle.main.isTestFlight {
                        SetupDetail(
                            label:
                                IconLabel(
                                    icon: "applewatch",
                                    title: String(localized: "Installing with TestFlight"),
                                    labelColor: Color.primary
                                ),
                            description:
                                Text("Because you installed via TestFlight, the Watch app may not auto-install MindfulPacer.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        ) {
                            Image(.testflightApp)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(height: 280, alignment: .top)
                                .clipped()
                                .padding(.horizontal)
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text(
                                    """
                                    1. Open **TestFlight** on your iPhone (paired with your Apple Watch).
                                    2. Under **Currently Testing**, tap **MindfulPacer**.
                                    3. If needed, install the iPhone app first by tapping **Install**.
                                    4. On the app’s page, scroll to the **Apple Watch** section and do one of the following:
                                        • Tap **Install** / **Update** / **Open**
                                        • Toggle **Show App on Apple Watch** **On**
                                    5. Wait for the spinner to finish; you can confirm in the **Watch** app under **My Watch → Installed on Apple Watch**.
                                    """
                                )
                            }
                        }
                    } else {
                        SetupDetail(
                            label:
                                IconLabel(
                                    icon: "arrow.down.applewatch",
                                    title: String(localized: "Installing on Apple Watch"),
                                    labelColor: Color.primary
                                ),
                            description:
                                Text("Can't find MindfulPacer on your Apple Watch?")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        ) {
                            VStack(spacing: 16) {
                                Text(
                                   """
                                   When pairing MindfulPacer with your Apple Watch, you can visualize your biometric data (including heart rate and steps) and receive reminders on your watch to reflect at times defined by you.
                                   MindfulPacer is automatically installed on your Apple Watch.
                                   """
                                )
                                .frame(maxWidth: .infinity, alignment: .leading)
                                
                                Image(.appleWatch)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(height: 256)
                                    .frame(maxWidth: .infinity, alignment: .center)
                                
                                Text(
                                   """
                                   1. Once your Apple Watch is connected to your iPhone, open the **Watch** app.
                                   2. Go to the **My Watch** tab.
                                   3. Scroll down to see **MindfulPacer** and tap **Install**.
                                   4. Once you tapped **Install**, make sure the toggle is set to **Show App** on Apple Watch.
                                   """
                                )
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    
                    SetupDetail(
                        label: IconLabel(
                            icon: "square.on.square.intersection.dashed",
                            title: String(localized: "Add to Your Watch Face"),
                            labelColor: Color.primary
                        ),
                        description: Text("See your monitoring status at a glance with a Complication.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    ) {
                        VStack(spacing: 16) {
                            Text("Add our status complication to your favorite watch face to instantly see if monitoring is active or inactive.")
                            
                                VStack(alignment: .leading, spacing: 16) {
                                    Picker(selection: $viewModel.selectedAppleWatchComplicationTyoe) {
                                        ForEach(AppleWatchComplicationType.allCases, id: \.rawValue) { complicationType in
                                            // Icons only: the four names do not fit next to each other in any
                                            // language. The name of the selected type is shown below.
                                            Label(complicationType.localized, systemImage: complicationType.icon)
                                                .labelStyle(.iconOnly)
                                                .tag(complicationType)
                                        }
                                    } label: {
                                        Label(viewModel.selectedAppleWatchComplicationTyoe.localized, systemImage: viewModel.selectedAppleWatchComplicationTyoe.icon)
                                    }
                                    .pickerStyle(.segmented)
                                    .tint(.accent)

                                    Text(viewModel.selectedAppleWatchComplicationTyoe.localized)
                                        .font(.subheadline.weight(.semibold))
                                        .frame(maxWidth: .infinity, alignment: .center)
                                        .accessibilityHidden(true)
                                    
                                    Image(viewModel.selectedAppleWatchComplicationTyoe.image)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(height: 256)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                }
                            
                            Text(
                                """
                                1. **Long-press** on your watch face and tap **Edit**.
                                2. Swipe left to the **Complications** screen.
                                3. Tap a slot, then scroll to **MindfulPacer** and select **Monitoring Status**.
                                """
                            )
                        }
                    }
                    
                    SetupDetail(
                        label: IconLabel(
                            icon: "arrow.turn.up.forward.iphone",
                            title: String(localized: "Stay in the App"),
                            labelColor: Color.primary
                        ),
                        description: Text("Choose to keep MindfulPacer open during a session.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    ) {
                        VStack(spacing: 16) {
                            Text("By default, the watch returns to the clock. For an immersive experience, you can have it always return to our app when monitoring is active.")
                            
                            CroppedIPhoneImage(
                                Image(.appleWatchReturnToClock),
                                heightRatio: 1,
                                fill: true
                            )
                            
                            Text(
                                """
                                1. Open the **Watch** app on your iPhone.
                                2. Tap **General**.
                                3. Tap **Return to Clock**.
                                4. Scroll down and select **MindfulPacer**.
                                5. Under **WHEN IN SESSION**, turn **Return to App** **On**.
                                """
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } footer: {
                        Button {
                            showReturnToAppInfoSheet.toggle()
                        } label: {
                           Label("More Info", systemImage: "info.circle.fill")
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                    .sheet(isPresented: $showReturnToAppInfoSheet) {
                        ReturnToAppInfoSheet()
                            .presentationDragIndicator(.visible)
                    }
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    let viewModel: OnboardingViewModel = ScenesContainer.shared.onboardingViewModel()
    OnboardingView.AppleWatchConnectionView(viewModel: viewModel)
}
