#include "InvincibleFlightHUD.h"

#include "Blueprint/WidgetTree.h"
#include "Components/Button.h"
#include "Components/CanvasPanel.h"
#include "Components/CanvasPanelSlot.h"
#include "Components/TextBlock.h"
#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "GameFramework/PlayerController.h"
#include "HAL/PlatformProperties.h"
#include "InputCoreTypes.h"
#include "InvincibleHeroCharacter.h"

void AInvincibleFlightHUD::BeginPlay()
{
    Super::BeginPlay();
    if (FPlatformProperties::IsMobilePlatform() && PlayerOwner)
    {
        MobileControls = CreateWidget<UInvincibleMobileControls>(PlayerOwner);
        if (MobileControls)
        {
            MobileControls->AddToViewport(20);
        }
    }
}

void AInvincibleFlightHUD::DrawHUD()
{
    Super::DrawHUD();
    if (!Canvas || !PlayerOwner)
    {
        return;
    }

    const AInvincibleHeroCharacter* Hero = Cast<AInvincibleHeroCharacter>(PlayerOwner->GetPawn());
    if (!Hero)
    {
        return;
    }

    const UEnum* FlightEnum = StaticEnum<EInvincibleFlightState>();
    const FString FlightState = FlightEnum
        ? FlightEnum->GetNameStringByValue(static_cast<int64>(Hero->GetFlightState()))
        : TEXT("Unknown");

    const float X = 32.0f;
    float Y = 32.0f;
    const float LineHeight = 24.0f;
    const FLinearColor Accent(0.12f, 0.62f, 1.0f, 1.0f);
    UFont* Font = GEngine ? GEngine->GetSmallFont() : nullptr;
    if (!Font)
    {
        return;
    }

    Canvas->SetDrawColor(FColor(235, 245, 255, 255));
    Canvas->DrawText(Font, TEXT("INVINCIBLE  |  FLIGHT TELEMETRY"), X, Y, 1.25f, 1.25f, FFontRenderInfo());
    Y += LineHeight * 1.5f;
    Canvas->DrawText(Font, FString::Printf(TEXT("STATE     %s"), *FlightState), X, Y, 1.1f, 1.1f, FFontRenderInfo());
    Y += LineHeight;
    Canvas->DrawText(Font, FString::Printf(TEXT("SPEED     %.1f m/s"), Hero->GetSpeedMetersPerSecond()), X, Y, 1.1f, 1.1f, FFontRenderInfo());
    Y += LineHeight;
    Canvas->DrawText(Font, FString::Printf(TEXT("DIVE      %3.0f%%"), Hero->GetDiveEnergy() * 100.0f), X, Y, 1.1f, 1.1f, FFontRenderInfo());
    Y += LineHeight;
    Canvas->DrawText(Font, FString::Printf(TEXT("BOOST     %3.0f%%"), Hero->GetBoostMeter() * 100.0f), X, Y, 1.1f, 1.1f, FFontRenderInfo());
    Y += LineHeight * 1.5f;
    Canvas->DrawText(Font, TEXT("WASD / LEFT STICK  MOVE"), X, Y, 0.9f, 0.9f, FFontRenderInfo());
    Y += LineHeight * 0.85f;
    Canvas->DrawText(Font, TEXT("SPACE / A  CLIMB    CTRL / B  DIVE"), X, Y, 0.9f, 0.9f, FFontRenderInfo());
    Y += LineHeight * 0.85f;
    Canvas->DrawText(Font, TEXT("SHIFT / RB  BOOST    ALT / LB  BRAKE"), X, Y, 0.9f, 0.9f, FFontRenderInfo());

    const float BarWidth = 180.0f;
    const float BarHeight = 6.0f;
    const float BarY = Y + LineHeight;
    Canvas->K2_DrawBox(FVector2D(X, BarY), FVector2D(BarWidth, BarHeight), 1.0f, FLinearColor(0.08f, 0.12f, 0.18f, 0.9f));
    Canvas->K2_DrawBox(FVector2D(X, BarY), FVector2D(BarWidth * Hero->GetBoostMeter(), BarHeight), 1.0f, Accent);
}

void UInvincibleMobileControls::NativeConstruct()
{
    Super::NativeConstruct();

    UCanvasPanel* Root = WidgetTree ? WidgetTree->ConstructWidget<UCanvasPanel>(UCanvasPanel::StaticClass(), TEXT("MobileFlightControls")) : nullptr;
    if (!Root)
    {
        return;
    }
    WidgetTree->RootWidget = Root;

    AddActionButton(Root, FText::FromString(TEXT("BOOST")), EKeys::Gamepad_RightShoulder, 0.0f);
    AddActionButton(Root, FText::FromString(TEXT("BRAKE")), EKeys::Gamepad_LeftShoulder, 78.0f);
    AddActionButton(Root, FText::FromString(TEXT("CLIMB")), EKeys::Gamepad_FaceButton_Bottom, 156.0f);
    AddActionButton(Root, FText::FromString(TEXT("DIVE")), EKeys::Gamepad_FaceButton_Right, 234.0f);
}

void UInvincibleMobileControls::AddActionButton(UCanvasPanel* Canvas, const FText& Label, const FKey& Key, float VerticalOffset)
{
    if (!Canvas)
    {
        return;
    }

    UButton* Button = WidgetTree->ConstructWidget<UButton>(UButton::StaticClass());
    UTextBlock* Text = WidgetTree->ConstructWidget<UTextBlock>(UTextBlock::StaticClass());
    Text->SetText(Label);
    Text->SetJustification(ETextJustify::Center);
    Button->SetContent(Text);

    UCanvasPanelSlot* Slot = Canvas->AddChildToCanvas(Button);
    Slot->SetAnchors(FAnchors(FVector2D(1.0f, 1.0f), FVector2D(1.0f, 1.0f)));
    Slot->SetAlignment(FVector2D(1.0f, 1.0f));
    Slot->SetPosition(FVector2D(-28.0f, -28.0f - VerticalOffset));
    Slot->SetSize(FVector2D(132.0f, 62.0f));

    if (Key == EKeys::Gamepad_RightShoulder)
    {
        Button->OnPressed.AddDynamic(this, &UInvincibleMobileControls::BoostPressed);
        Button->OnReleased.AddDynamic(this, &UInvincibleMobileControls::BoostReleased);
    }
    else if (Key == EKeys::Gamepad_LeftShoulder)
    {
        Button->OnPressed.AddDynamic(this, &UInvincibleMobileControls::BrakePressed);
        Button->OnReleased.AddDynamic(this, &UInvincibleMobileControls::BrakeReleased);
    }
    else if (Key == EKeys::Gamepad_FaceButton_Bottom)
    {
        Button->OnPressed.AddDynamic(this, &UInvincibleMobileControls::ClimbPressed);
        Button->OnReleased.AddDynamic(this, &UInvincibleMobileControls::ClimbReleased);
    }
    else
    {
        Button->OnPressed.AddDynamic(this, &UInvincibleMobileControls::DivePressed);
        Button->OnReleased.AddDynamic(this, &UInvincibleMobileControls::DiveReleased);
    }
}

void UInvincibleMobileControls::SendKey(const FKey& Key, EInputEvent Event)
{
    if (APlayerController* PC = GetOwningPlayer())
    {
        PC->InputKey(Key, Event, Event == IE_Pressed ? 1.0f : 0.0f, true);
    }
}

void UInvincibleMobileControls::BoostPressed() { SendKey(EKeys::Gamepad_RightShoulder, IE_Pressed); }
void UInvincibleMobileControls::BoostReleased() { SendKey(EKeys::Gamepad_RightShoulder, IE_Released); }
void UInvincibleMobileControls::BrakePressed() { SendKey(EKeys::Gamepad_LeftShoulder, IE_Pressed); }
void UInvincibleMobileControls::BrakeReleased() { SendKey(EKeys::Gamepad_LeftShoulder, IE_Released); }
void UInvincibleMobileControls::ClimbPressed() { SendKey(EKeys::Gamepad_FaceButton_Bottom, IE_Pressed); }
void UInvincibleMobileControls::ClimbReleased() { SendKey(EKeys::Gamepad_FaceButton_Bottom, IE_Released); }
void UInvincibleMobileControls::DivePressed() { SendKey(EKeys::Gamepad_FaceButton_Right, IE_Pressed); }
void UInvincibleMobileControls::DiveReleased() { SendKey(EKeys::Gamepad_FaceButton_Right, IE_Released); }
