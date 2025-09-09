                ======= Pneumonia Prediction SQL Script ========
                
-- Step 1: Create the PNEUMONINA_DB database

CREATE OR REPLACE DATABASE PNUEMONIA_DB;
USE DATABASE PNUEMONIA_DB;

-- Step 2: Stage Creation - Let us create a stage for storing the xray images.

CREATE OR REPLACE STAGE PNUEMONIA_DB.PUBLIC.DIAG_STAGE 
ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE') 
DIRECTORY = (ENABLE = True);

-- Step 3: Navigate to Snowsight and ensure that you have loaded all the xray images to this stage (DIAG_STAGE) before proceeding with Step 4.

-- Step 4: Query the Stage

SELECT * FROM DIRECTORY (@DIAG_STAGE);

-- This would return a row for each of the xray Images that were uploaded to stage

-- Step  5: Leverage the TO_FILE function to work with unstructured data

SELECT RELATIVE_PATH, TO_FILE(FILE_URL) FROM DIRECTORY (@DIAG_STAGE);

-- Look at any specific row returned by the above query that leverages TO_FILE. 
-- It returns very useful information such as the type of file (CONTENT_TYPE), along with other metadata such as last modified timestamp, size of file etc

-- We will now create a table with this unstructured column by leveraging the file type

-- Step 6: Navigate to Snowsight - Import and load the PATIENT_RECORDS table from the PATIENT_RECORDS csv file. 

-- Step 7: Query the PATIENT_RECORDS table

SELECT * FROM PATIENT_RECORDS;

-- Step 8: Create the PATIENT_DIAGNOSIS table (We will be storing the AI DIAGNOSIS and OBSERVATIONS in this table )

create or replace TABLE PNUEMONIA_DB.PUBLIC.PATIENT_DIAGNOSIS (
PATIENT_ID VARCHAR(16777216),
FILE_NAME VARCHAR(16777216),
AGE NUMBER(38,0),
GENDER VARCHAR(16777216),
SMOKING_STATUS VARCHAR(16777216),
PRE_EXISTING_CONDITION VARCHAR(16777216),
OXYGEN_SATURATION NUMBER(38,0),
TEMPERATURE FLOAT,
COUGH_SEVERITY VARCHAR(16777216),
DOCTOR VARCHAR(16777216),
DIAGNOSIS VARCHAR(16777216),
AI_MODEL_DIAGNOSIS VARCHAR(16777216),
OBSERVATIONS VARCHAR(16777216)
);
--

-- Step 9: Create the DIAGNOSIS_ESCALATION table (For Escalation to Doctor / Medical Personnel for further verification)

create or replace TABLE PNUEMONIA_DB.PUBLIC.DIAGNOSIS_ESCALATION (
PATIENT_ID VARCHAR(16777216),
FILE_NAME VARCHAR(16777216),
DOCTOR VARCHAR(16777216),
AI_MODEL_DIAGNOSIS VARCHAR(16777216),
OBSERVATIONS VARCHAR(16777216)
);


-- Step 10: Classify images and Detect the presence of pneumonia and related observations.
-- Now let us use this in a CORTEX COMPLETE function to classify pneumonia or nor and record the associated observations

SELECT 
PATIENT_ID,
FILE_NAME,AGE,GENDER,
SMOKING_STATUS, 
PRE_EXISTING_CONDITION,
OXYGEN_SATURATION,TEMPERATURE,
COUGH_SEVERITY,
DOCTOR,
DIAGNOSIS, 
SNOWFLAKE.CORTEX.COMPLETE('claude-3-5-sonnet', 'Classify the lung image: "Pneumonia" or "Normal". Respond with only one word.',TO_FILE(D.FILE_URL)) AS AI_MODEL_DIAGNOSIS,
CASE WHEN AI_MODEL_DIAGNOSIS ='Pneumonia' THEN SNOWFLAKE.CORTEX.COMPLETE('Claude-3-5-sonnet', 'Explain why it is classified as Pneumonia.
 Do not say sentences like, "This chest X-ray shows several characteristic features of pneumonia:"', TO_FILE(D.FILE_URL)) ELSE 'No Pneumonia Detected' END OBSERVATIONS
FROM PATIENT_RECORDS P
JOIN DIRECTORY(@DIAG_STAGE) D
ON D.RELATIVE_PATH = P.FILE_NAME;

-- Step 11: we will insert this to the PATIENT_DIAGNOSIS table


INSERT INTO PNUEMONIA_DB.PUBLIC.PATIENT_DIAGNOSIS 
(SELECT  PATIENT_ID,FILE_NAME,AGE,GENDER,SMOKING_STATUS,PRE_EXISTING_CONDITION,OXYGEN_SATURATION,TEMPERATURE,COUGH_SEVERITY,
DOCTOR, 
DIAGNOSIS, 
SNOWFLAKE.CORTEX.COMPLETE('claude-3-5-sonnet', 'Classify the lung image: "Pneumonia" or "Normal". Respond with only one word.',TO_FILE(D.FILE_URL)) AS AI_MODEL_DIAGNOSIS,
CASE WHEN AI_MODEL_DIAGNOSIS ='Pneumonia' THEN SNOWFLAKE.CORTEX.COMPLETE('Claude-3-5-sonnet', 'Explain why it is classified as Pneumonia.
 Do not say sentences like, "This chest X-ray shows several characteristic features of pneumonia:"', TO_FILE(D.FILE_URL)) ELSE 'No Pneumonia Detected' END OBSERVATIONS
FROM PATIENT_RECORDS P
JOIN DIRECTORY(@DIAG_STAGE) D
ON D.RELATIVE_PATH = P.FILE_NAME
WHERE NOT EXISTS (SELECT 1 FROM PATIENT_DIAGNOSIS PS WHERE PS.FILE_NAME  = P.FILE_NAME));

-- Step 12: Query the table and review the results and the AI observations for a patient

SELECT PATIENT_ID, AGE,FILE_NAME,AI_MODEL_DIAGNOSIS, OBSERVATIONS FROM PNUEMONIA_DB.PUBLIC.PATIENT_DIAGNOSIS;
SELECT OBSERVATIONS FROM PATIENT_DIAGNOSIS WHERE PATIENT_ID='P65456';