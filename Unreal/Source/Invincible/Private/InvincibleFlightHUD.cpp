#include "InvincibleFlightHUD.h"

#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "GameFramework/PlayerController.h"
#include "InvincibleHeroCharacter.h"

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
    const FLinearColor TextColor(0.92f, 0.96f, 1.0f, 1.0f);
    const UFont* Font = GEngine ? GEngine->GetSmallFont() : nullptr;
    if (!Font)
    {
        return;
    }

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
    Canvas->SetDrawColor(TextColor.ToFColor(true));
}
