using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Irteqi.Services.Database.Migrations
{
    /// <inheritdoc />
    public partial class DoradePoslijePregleda : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_PlanTasks_MemorizedSegments_MemorizedSegmentId",
                table: "PlanTasks");

            migrationBuilder.DropIndex(
                name: "IX_PlanTasks_MemorizedSegmentId",
                table: "PlanTasks");

            migrationBuilder.DropColumn(
                name: "MemorizedSegmentId",
                table: "PlanTasks");

            migrationBuilder.AlterColumn<int>(
                name: "ChangedById",
                table: "StatusChangeLogs",
                type: "int",
                nullable: true,
                oldClrType: typeof(int),
                oldType: "int");

            migrationBuilder.AddColumn<int>(
                name: "CityId",
                table: "EnrollmentRequests",
                type: "int",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "DailyMinutes",
                table: "EnrollmentRequests",
                type: "int",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<DateOnly>(
                name: "DateOfBirth",
                table: "EnrollmentRequests",
                type: "date",
                nullable: false,
                defaultValue: new DateOnly(1, 1, 1));

            migrationBuilder.AddColumn<int>(
                name: "Goal",
                table: "EnrollmentRequests",
                type: "int",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<string>(
                name: "GoalNote",
                table: "EnrollmentRequests",
                type: "nvarchar(300)",
                maxLength: 300,
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "LevelId",
                table: "EnrollmentRequests",
                type: "int",
                nullable: false,
                defaultValue: 0);

            // Raniji zahtjevi nisu čuvali podatke iz upitnika, pa dobijaju one iz profila učenika.
            migrationBuilder.Sql(
                """
                UPDATE e
                SET e.CityId = u.CityId, e.DateOfBirth = p.DateOfBirth, e.LevelId = p.LevelId,
                    e.Goal = p.Goal, e.GoalNote = p.GoalNote, e.DailyMinutes = p.DailyMinutes
                FROM EnrollmentRequests e
                JOIN Users u ON u.Id = e.StudentId
                JOIN StudentProfiles p ON p.UserId = e.StudentId
                """);

            migrationBuilder.CreateIndex(
                name: "IX_EnrollmentRequests_CityId",
                table: "EnrollmentRequests",
                column: "CityId");

            migrationBuilder.CreateIndex(
                name: "IX_EnrollmentRequests_LevelId",
                table: "EnrollmentRequests",
                column: "LevelId");

            migrationBuilder.AddForeignKey(
                name: "FK_EnrollmentRequests_Cities_CityId",
                table: "EnrollmentRequests",
                column: "CityId",
                principalTable: "Cities",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_EnrollmentRequests_Levels_LevelId",
                table: "EnrollmentRequests",
                column: "LevelId",
                principalTable: "Levels",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_EnrollmentRequests_Cities_CityId",
                table: "EnrollmentRequests");

            migrationBuilder.DropForeignKey(
                name: "FK_EnrollmentRequests_Levels_LevelId",
                table: "EnrollmentRequests");

            migrationBuilder.DropIndex(
                name: "IX_EnrollmentRequests_CityId",
                table: "EnrollmentRequests");

            migrationBuilder.DropIndex(
                name: "IX_EnrollmentRequests_LevelId",
                table: "EnrollmentRequests");

            migrationBuilder.DropColumn(
                name: "CityId",
                table: "EnrollmentRequests");

            migrationBuilder.DropColumn(
                name: "DailyMinutes",
                table: "EnrollmentRequests");

            migrationBuilder.DropColumn(
                name: "DateOfBirth",
                table: "EnrollmentRequests");

            migrationBuilder.DropColumn(
                name: "Goal",
                table: "EnrollmentRequests");

            migrationBuilder.DropColumn(
                name: "GoalNote",
                table: "EnrollmentRequests");

            migrationBuilder.DropColumn(
                name: "LevelId",
                table: "EnrollmentRequests");

            migrationBuilder.AlterColumn<int>(
                name: "ChangedById",
                table: "StatusChangeLogs",
                type: "int",
                nullable: false,
                defaultValue: 0,
                oldClrType: typeof(int),
                oldType: "int",
                oldNullable: true);

            migrationBuilder.AddColumn<int>(
                name: "MemorizedSegmentId",
                table: "PlanTasks",
                type: "int",
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_PlanTasks_MemorizedSegmentId",
                table: "PlanTasks",
                column: "MemorizedSegmentId");

            migrationBuilder.AddForeignKey(
                name: "FK_PlanTasks_MemorizedSegments_MemorizedSegmentId",
                table: "PlanTasks",
                column: "MemorizedSegmentId",
                principalTable: "MemorizedSegments",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);
        }
    }
}
