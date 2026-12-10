#include "InvincibleTelemetrySubsystem.h"

#include "InvincibleHeroCharacter.h"

#include "Camera/PlayerCameraManager.h"
#include "Engine/Engine.h"
#include "Engine/EngineGlobals.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/Actor.h"
#include "GameFramework/PlayerController.h"
#include "HAL/PlatformTime.h"
#include "Misc/CommandLine.h"
#include "Misc/FileHelper.h"
#include "Misc/Parse.h"
#include "Misc/Paths.h"
#include "HAL/FileManager.h"
#include "Modules/ModuleManager.h"

DEFINE_LOG_CATEGORY_STATIC(LogInvincibleTelemetry, Log, All);

void UInvincibleTelemetrySubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
    Super::Initialize(Collection);
    bCaptureRequested = FParse::Param(FCommandLine::Get(), TEXT("invincible-capture"));
    if (bCaptureRequested)
    {
        UE_LOG(LogInvincibleTelemetry, Log, TEXT("Capture requested by command line."));
    }
}

void UInvincibleTelemetrySubsystem::Deinitialize()
{
    StopCapture();
    Super::Deinitialize();
}

void UInvincibleTelemetrySubsystem::Tick(float DeltaTime)
{
    if (bCaptureRequested && !bCapturing)
    {
        StartCapture();
    }

    if (!bCapturing)
    {
        return;
    }

    const double Now = FPlatformTime::Seconds();
    if (!HeroActor.IsValid() && Now >= NextHeroSearchSeconds)
    {
        TryFindHeroActor();
        NextHeroSearchSeconds = Now + 0.5;
    }

    FVector HeroLocation = FVector::ZeroVector;
    FVector HeroVelocity = FVector::ZeroVector;
    const bool bHeroValid = HeroActor.IsValid();
    if (bHeroValid)
    {
        HeroLocation = HeroActor->GetActorLocation();
        HeroVelocity = HeroActor->GetVelocity();
    }

    FVector CameraLocation = FVector::ZeroVector;
    FRotator CameraRotation = FRotator::ZeroRotator;
    bool bCameraValid = false;
    if (UWorld* World = GetWorld())
    {
        if (APlayerController* Controller = World->GetFirstPlayerController())
        {
            if (APlayerCameraManager* CameraManager = Controller->PlayerCameraManager)
            {
                CameraLocation = CameraManager->GetCameraLocation();
                CameraRotation = CameraManager->GetCameraRotation();
                bCameraValid = true;
            }
        }
    }

    FString FlightStateName = TEXT("N/A");
    float DiveEnergyValue = -1.0f;
    float BoostMeterValue = -1.0f;
    float HeroSpeedMetersPerSecond = -1.0f;
    if (const AInvincibleHeroCharacter* Hero = Cast<AInvincibleHeroCharacter>(HeroActor.Get()))
    {
        const UEnum* FlightEnum = StaticEnum<EInvincibleFlightState>();
        FlightStateName = FlightEnum
            ? FlightEnum->GetNameStringByValue(static_cast<int64>(Hero->GetFlightState()))
            : TEXT("Unknown");
        DiveEnergyValue = Hero->GetDiveEnergy();
        BoostMeterValue = Hero->GetBoostMeter();
        HeroSpeedMetersPerSecond = Hero->GetSpeedMetersPerSecond();
    }

    CsvBuffer += FString::Printf(
        TEXT("%.9f,%llu,%.6f,%s,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%s,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%s,N/A,%.3f,%.3f,%.3f\\n"),
        Now,
        static_cast<unsigned long long>(GFrameCounter),
        DeltaTime,
        bHeroValid ? TEXT("true") : TEXT("false"),
        HeroLocation.X, HeroLocation.Y, HeroLocation.Z,
        HeroVelocity.X, HeroVelocity.Y, HeroVelocity.Z,
        bCameraValid ? TEXT("true") : TEXT("false"),
        CameraLocation.X, CameraLocation.Y, CameraLocation.Z,
        CameraRotation.Pitch, CameraRotation.Yaw, CameraRotation.Roll,
        *FlightStateName,
        HeroSpeedMetersPerSecond, DiveEnergyValue, BoostMeterValue
    );

    if (CaptureDurationSeconds > 0.0f && Now - CaptureStartSeconds >= CaptureDurationSeconds)
    {
        StopCapture();
    }
}

TStatId UInvincibleTelemetrySubsystem::GetStatId() const
{
    RETURN_QUICK_DECLARE_CYCLE_STAT(UInvincibleTelemetrySubsystem, STATGROUP_Tickables);
}

bool UInvincibleTelemetrySubsystem::IsTickable() const
{
    return GetWorld() && GetWorld()->IsGameWorld() && (bCaptureRequested || bCapturing);
}

void UInvincibleTelemetrySubsystem::StartCapture()
{
    if (bCapturing)
    {
        return;
    }

    FString CommandLinePath;
    FParse::Value(FCommandLine::Get(), TEXT("invincible-telemetry="), CommandLinePath);
    if (!CommandLinePath.IsEmpty())
    {
        OutputPath = FPaths::ConvertRelativePathToFull(CommandLinePath);
    }
    else
    {
        OutputPath = FPaths::Combine(FPaths::ProjectSavedDir(), TEXT("Invincible"), TEXT("telemetry.csv"));
    }

    FString DurationArgument;
    if (FParse::Value(FCommandLine::Get(), TEXT("invincible-capture-seconds="), DurationArgument))
    {
        CaptureDurationSeconds = FMath::Max(1.0f, FCString::Atof(*DurationArgument));
    }

    const FString OutputDirectory = FPaths::GetPath(OutputPath);
    IFileManager::Get().MakeDirectory(*OutputDirectory, true);

    CsvBuffer = TEXT("monotonic_seconds,frame_counter,delta_seconds,hero_valid,hero_x,hero_y,hero_z,velocity_x,velocity_y,velocity_z,camera_valid,camera_x,camera_y,camera_z,camera_pitch,camera_yaw,camera_roll,flight_state,combat_state,hero_speed_mps,dive_energy,boost_meter\\n");
    EventBuffer.Reset();
    CaptureStartSeconds = FPlatformTime::Seconds();
    NextHeroSearchSeconds = 0.0;
    bCaptureRequested = false;
    bCapturing = true;

    TryFindHeroActor();
    UE_LOG(LogInvincibleTelemetry, Log, TEXT("Telemetry capture started: %s"), *OutputPath);
}

void UInvincibleTelemetrySubsystem::StopCapture()
{
    if (!bCapturing)
    {
        return;
    }

    bCapturing = false;
    const bool bCsvSaved = FFileHelper::SaveStringToFile(
        CsvBuffer, *OutputPath, FFileHelper::EEncodingOptions::ForceUTF8WithoutBOM);
    const FString EventsPath = FPaths::Combine(FPaths::GetPath(OutputPath), TEXT("events.jsonl"));
    const bool bEventsSaved = FFileHelper::SaveStringToFile(
        EventBuffer, *EventsPath, FFileHelper::EEncodingOptions::ForceUTF8WithoutBOM);

    if (bCsvSaved && bEventsSaved)
    {
        UE_LOG(LogInvincibleTelemetry, Log, TEXT("Telemetry capture saved. CSV: %s Events: %s"), *OutputPath, *EventsPath);
    }
    else
    {
        UE_LOG(LogInvincibleTelemetry, Error, TEXT("Failed to save one or more telemetry outputs."));
    }
}

void UInvincibleTelemetrySubsystem::SetHeroActor(AActor* Hero)
{
    HeroActor = Hero;
}

void UInvincibleTelemetrySubsystem::RecordEvent(FName EventName, AActor* InstigatorActor, AActor* TargetActor)
{
    if (!bCapturing || EventName.IsNone())
    {
        return;
    }

    const double Now = FPlatformTime::Seconds();
    const FString InstigatorName = InstigatorActor ? InstigatorActor->GetName() : TEXT("N/A");
    const FString TargetName = TargetActor ? TargetActor->GetName() : TEXT("N/A");
    EventBuffer += FString::Printf(
        TEXT("{\"monotonic_seconds\":%.9f,\"frame_counter\":%llu,\"event\":\"%s\",\"instigator\":\"%s\",\"target\":\"%s\"}\n"),
        Now,
        static_cast<unsigned long long>(GFrameCounter),
        *EscapeJson(EventName.ToString()),
        *EscapeJson(InstigatorName),
        *EscapeJson(TargetName)
    );
}

void UInvincibleTelemetrySubsystem::TryFindHeroActor()
{
    UWorld* World = GetWorld();
    if (!World)
    {
        return;
    }

    for (TActorIterator<AActor> It(World); It; ++It)
    {
        if (It->ActorHasTag(TEXT("InvincibleHero")))
        {
            HeroActor = *It;
            return;
        }
    }
}

FString UInvincibleTelemetrySubsystem::EscapeJson(const FString& Value)
{
    FString Escaped = Value;
    Escaped.ReplaceInline(TEXT("\\"), TEXT("\\\\"));
    Escaped.ReplaceInline(TEXT("\""), TEXT("\\\""));
    Escaped.ReplaceInline(TEXT("\r"), TEXT("\\r"));
    Escaped.ReplaceInline(TEXT("\n"), TEXT("\\n"));
    return Escaped;
}

IMPLEMENT_MODULE(FDefaultModuleImpl, InvincibleTelemetry)
