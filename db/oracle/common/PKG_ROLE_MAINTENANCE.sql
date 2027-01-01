CREATE OR REPLACE PACKAGE pkg_role_maintenance AS

  TYPE t_role_detail_rec IS RECORD (
    role_function   smtb_role_detail.role_function%TYPE,
    control_string  smtb_role_detail.control_string%TYPE,
    branch_code     smtb_role_detail.branch_code%TYPE,
    rad_function_id smtb_role_detail.rad_function_id%TYPE);
  TYPE t_role_detail_tab IS TABLE OF t_role_detail_rec INDEX BY PLS_INTEGER;
  TYPE t_branch_tab IS TABLE OF smtb_role_branches.branch%TYPE INDEX BY PLS_INTEGER;

  PROCEDURE create_role(
    p_role_id                 IN smtb_role_master.role_id%TYPE,
    p_role_description        IN smtb_role_master.role_description%TYPE,
    p_maker_id                IN smtb_role_master.maker_id%TYPE,
    p_details                 IN t_role_detail_tab,
    p_branches                IN t_branch_tab,
    p_branches_allowed        IN smtb_role_master.branches_allowed%TYPE DEFAULT 'N',
    p_accclass_allowed        IN smtb_role_master.accclass_allowed%TYPE DEFAULT 'N',
    p_customer_specific       IN smtb_role_master.customer_specific%TYPE DEFAULT 0,
    p_branch_vlt_role         IN smtb_role_master.branch_vlt_role%TYPE DEFAULT NULL,
    p_branch_role_cat         IN smtb_role_master.branch_role_cat%TYPE DEFAULT NULL,
    p_branch_role_level       IN smtb_role_master.branch_role_level%TYPE DEFAULT NULL,
    p_branch_pwd_reset_freq   IN smtb_role_master.branch_pwd_reset_freq%TYPE DEFAULT NULL,
    p_branch_role             IN smtb_role_master.branch_role%TYPE DEFAULT NULL,
    p_flg_product             IN smtb_role_master.flg_product%TYPE DEFAULT NULL);
END pkg_role_maintenance;
/
CREATE OR REPLACE PACKAGE BODY pkg_role_maintenance AS

  PROCEDURE create_role(
    p_role_id IN smtb_role_master.role_id%TYPE,
    p_role_description IN smtb_role_master.role_description%TYPE,
    p_maker_id IN smtb_role_master.maker_id%TYPE,
    p_details IN t_role_detail_tab,
    p_branches IN t_branch_tab,
    p_branches_allowed IN smtb_role_master.branches_allowed%TYPE DEFAULT 'N',
    p_accclass_allowed IN smtb_role_master.accclass_allowed%TYPE DEFAULT 'N',
    p_customer_specific IN smtb_role_master.customer_specific%TYPE DEFAULT 0,
    p_branch_vlt_role IN smtb_role_master.branch_vlt_role%TYPE DEFAULT NULL,
    p_branch_role_cat IN smtb_role_master.branch_role_cat%TYPE DEFAULT NULL,
    p_branch_role_level IN smtb_role_master.branch_role_level%TYPE DEFAULT NULL,
    p_branch_pwd_reset_freq IN smtb_role_master.branch_pwd_reset_freq%TYPE DEFAULT NULL,
    p_branch_role IN smtb_role_master.branch_role%TYPE DEFAULT NULL,
    p_flg_product IN smtb_role_master.flg_product%TYPE DEFAULT NULL) IS

    TYPE t_seen_tab IS TABLE OF BOOLEAN INDEX BY VARCHAR2(50);
    l_seen_functions t_seen_tab;
    l_seen_branches  t_seen_tab;
    l_role_id        smtb_role_master.role_id%TYPE := UPPER(TRIM(p_role_id));
    l_detail_idx     PLS_INTEGER;
    l_branch_idx     PLS_INTEGER;
    l_function       smtb_role_detail.role_function%TYPE;
    l_control        smtb_role_detail.control_string%TYPE;
    l_branch         smtb_role_branches.branch%TYPE;
    l_count          PLS_INTEGER;
  BEGIN
    SAVEPOINT sp_role_create;

    IF l_role_id IS NULL THEN RAISE_APPLICATION_ERROR(-20001, 'ROLE_ID is required.'); END IF;
    IF TRIM(p_role_description) IS NULL THEN RAISE_APPLICATION_ERROR(-20002, 'ROLE_DESCRIPTION is required.'); END IF;
    IF TRIM(p_maker_id) IS NULL THEN RAISE_APPLICATION_ERROR(-20003, 'MAKER_ID is required.'); END IF;
    IF UPPER(NVL(TRIM(p_branches_allowed), 'N')) NOT IN ('Y','N') THEN
      RAISE_APPLICATION_ERROR(-20004, 'BRANCHES_ALLOWED must be Y or N.');
    END IF;
    IF UPPER(NVL(TRIM(p_accclass_allowed), 'N')) NOT IN ('Y','N') THEN
      RAISE_APPLICATION_ERROR(-20005, 'ACCCLASS_ALLOWED must be Y or N.');
    END IF;
    IF NVL(p_customer_specific, 0) NOT IN (0,1) THEN
      RAISE_APPLICATION_ERROR(-20006, 'CUSTOMER_SPECIFIC must be 0 or 1.');
    END IF;
    IF p_details.COUNT = 0 THEN RAISE_APPLICATION_ERROR(-20007, 'At least one role function is required.'); END IF;
    IF UPPER(NVL(TRIM(p_branches_allowed), 'N')) = 'Y' AND p_branches.COUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20008, 'Provide at least one branch when BRANCHES_ALLOWED = Y.');
    END IF;

    SELECT COUNT(*) INTO l_count FROM smtb_role_master WHERE role_id = l_role_id;
    IF l_count > 0 THEN RAISE_APPLICATION_ERROR(-20009, 'Role already exists: ' || l_role_id); END IF;

    l_detail_idx := p_details.FIRST;
    WHILE l_detail_idx IS NOT NULL LOOP
      l_function := UPPER(TRIM(p_details(l_detail_idx).role_function));
      l_control  := TRIM(p_details(l_detail_idx).control_string);
      IF l_function IS NULL THEN RAISE_APPLICATION_ERROR(-20010, 'ROLE_FUNCTION is required at detail row ' || l_detail_idx || '.'); END IF;
      IF l_control IS NULL OR NOT REGEXP_LIKE(l_control, '^[01]{16}$') THEN
        RAISE_APPLICATION_ERROR(-20011, 'CONTROL_STRING must contain 16 binary digits for ' || l_function || '.');
      END IF;
      IF l_seen_functions.EXISTS(l_function) THEN RAISE_APPLICATION_ERROR(-20012, 'Duplicate ROLE_FUNCTION: ' || l_function); END IF;
      l_seen_functions(l_function) := TRUE;
      IF p_details(l_detail_idx).branch_code IS NOT NULL AND LENGTH(TRIM(p_details(l_detail_idx).branch_code)) > 3 THEN
        RAISE_APPLICATION_ERROR(-20013, 'BRANCH_CODE must not exceed 3 characters for ' || l_function || '.');
      END IF;
      l_detail_idx := p_details.NEXT(l_detail_idx);
    END LOOP;

    l_branch_idx := p_branches.FIRST;
    WHILE l_branch_idx IS NOT NULL LOOP
      l_branch := UPPER(TRIM(p_branches(l_branch_idx)));
      IF l_branch IS NULL THEN RAISE_APPLICATION_ERROR(-20015, 'BRANCH is required at row ' || l_branch_idx || '.'); END IF;
      IF LENGTH(l_branch) > 3 THEN RAISE_APPLICATION_ERROR(-20016, 'BRANCH must not exceed 3 characters: ' || l_branch); END IF;
      IF l_seen_branches.EXISTS(l_branch) THEN RAISE_APPLICATION_ERROR(-20017, 'Duplicate BRANCH: ' || l_branch); END IF;
      l_seen_branches(l_branch) := TRUE;
      l_branch_idx := p_branches.NEXT(l_branch_idx);
    END LOOP;

    INSERT INTO smtb_role_master(
      role_id, role_description, branches_allowed, accclass_allowed, customer_specific,
      maker_id, maker_dt_stamp, checker_id, checker_dt_stamp, mod_no, once_auth,
      record_stat, auth_stat, branch_vlt_role, branch_role_cat, branch_role_level,
      branch_pwd_reset_freq, branch_role, flg_product)
    VALUES (
      l_role_id, TRIM(p_role_description), UPPER(NVL(TRIM(p_branches_allowed),'N')),
      UPPER(NVL(TRIM(p_accclass_allowed),'N')), NVL(p_customer_specific,0),
      TRIM(p_maker_id), SYSDATE, NULL, NULL, 1, 'N', 'O', 'U',
      p_branch_vlt_role, p_branch_role_cat, p_branch_role_level,
      p_branch_pwd_reset_freq, p_branch_role, p_flg_product);

    l_detail_idx := p_details.FIRST;
    WHILE l_detail_idx IS NOT NULL LOOP
      l_control := TRIM(p_details(l_detail_idx).control_string);
      INSERT INTO smtb_role_detail(
        role_id, role_function, control_string,
        control_1, control_2, control_3, control_4, control_5, control_6, control_7, control_8,
        control_9, control_10, control_11, control_12, control_13, control_14, control_15, control_16,
        auth_stat, branch_code, rad_function_id)
      VALUES (
        l_role_id, UPPER(TRIM(p_details(l_detail_idx).role_function)), l_control,
        TO_NUMBER(SUBSTR(l_control,1,1)), TO_NUMBER(SUBSTR(l_control,2,1)),
        TO_NUMBER(SUBSTR(l_control,3,1)), TO_NUMBER(SUBSTR(l_control,4,1)),
        TO_NUMBER(SUBSTR(l_control,5,1)), TO_NUMBER(SUBSTR(l_control,6,1)),
        TO_NUMBER(SUBSTR(l_control,7,1)), TO_NUMBER(SUBSTR(l_control,8,1)),
        TO_NUMBER(SUBSTR(l_control,9,1)), TO_NUMBER(SUBSTR(l_control,10,1)),
        TO_NUMBER(SUBSTR(l_control,11,1)), TO_NUMBER(SUBSTR(l_control,12,1)),
        TO_NUMBER(SUBSTR(l_control,13,1)), TO_NUMBER(SUBSTR(l_control,14,1)),
        TO_NUMBER(SUBSTR(l_control,15,1)), TO_NUMBER(SUBSTR(l_control,16,1)),
        'U', TRIM(p_details(l_detail_idx).branch_code), TRIM(p_details(l_detail_idx).rad_function_id));
      l_detail_idx := p_details.NEXT(l_detail_idx);
    END LOOP;

    l_branch_idx := p_branches.FIRST;
    WHILE l_branch_idx IS NOT NULL LOOP
      INSERT INTO smtb_role_branches(branch, role_id)
      VALUES (UPPER(TRIM(p_branches(l_branch_idx))), l_role_id);
      l_branch_idx := p_branches.NEXT(l_branch_idx);
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN ROLLBACK TO sp_role_create; RAISE;
  END create_role;
END pkg_role_maintenance;
/
