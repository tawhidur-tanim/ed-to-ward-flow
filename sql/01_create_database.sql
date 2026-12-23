IF DB_ID('WardFlow') IS NULL CREATE DATABASE WardFlow;
GO
USE WardFlow;
GO
IF SCHEMA_ID('staging') IS NULL EXEC ('CREATE SCHEMA staging');
IF SCHEMA_ID('core')    IS NULL EXEC ('CREATE SCHEMA core');
IF SCHEMA_ID('report')  IS NULL EXEC ('CREATE SCHEMA report');
IF SCHEMA_ID('answers') IS NULL EXEC ('CREATE SCHEMA answers');   -- only the tests read this
GO
