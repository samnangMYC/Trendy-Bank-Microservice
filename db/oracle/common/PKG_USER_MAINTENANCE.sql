CREATE OR REPLACE PACKAGE pkg_user_maintenance AS

  TYPE t_user_rec IS RECORD (
    user_id smtb_user.user_id%TYPE, start_date smtb_user.start_date%TYPE,
    user_name smtb_user.user_name%TYPE, till_allowed smtb_user.till_allowed%TYPE,
    branches_allowed smtb_user.branches_allowed%TYPE, max_override_amt smtb_user.max_override_amt%TYPE,
    time_level smtb_user.time_level%TYPE, user_category smtb_user.user_category%TYPE,
    user_status smtb_user.user_status%TYPE, end_date smtb_user.end_date%TYPE,
    max_txn_amt smtb_user.max_txn_amt%TYPE, max_auth_amt smtb_user.max_auth_amt%TYPE,
    force_passwd_change smtb_user.force_passwd_change%TYPE, user_language smtb_user.user_language%TYPE,
    startup_function smtb_user.startup_function%TYPE, home_branch smtb_user.home_branch%TYPE,
    fwdrew_count smtb_user.fwdrew_count%TYPE, gl_allowed smtb_user.gl_allowed%TYPE,
    exit_function smtb_user.exit_function%TYPE, user_txn_limit smtb_user.user_txn_limit%TYPE
  );
  TYPE t_branch_tab IS TABLE OF smtb_user_branches.branch%TYPE INDEX BY PLS_INTEGER;
  TYPE t_user_role_rec IS RECORD (
    role_id smtb_user_role.role_id%TYPE, branch_code smtb_user_role.branch_code%TYPE,
    module_code smtb_user_role.module_code%TYPE
  );
  TYPE t_user_role_tab IS TABLE OF t_user_role_rec INDEX BY PLS_INTEGER;
  PROCEDURE create_user(
    p_user IN t_user_rec, p_maker_id IN smtb_user.maker_id%TYPE,
    p_branches IN t_branch_tab, p_roles IN t_user_role_tab,
    p_ACCLASS_ALLOWED IN VARCHAR2, p_products_allowed IN VARCHAR2
  );
END pkg_user_maintenance;
/
CREATE OR REPLACE PACKAGE BODY pkg_user_maintenance AS

  FUNCTION has_branch(p_branches IN t_branch_tab, p_branch IN smtb_user_branches.branch%TYPE)
    RETURN BOOLEAN IS
    l_idx PLS_INTEGER;
  BEGIN
    l_idx := p_branches.FIRST;
    WHILE l_idx IS NOT NULL LOOP
      IF p_branches(l_idx) = p_branch THEN RETURN TRUE; END IF;
      l_idx := p_branches.NEXT(l_idx);
    END LOOP;
    RETURN FALSE;
  END has_branch;

  PROCEDURE create_user(
    p_user IN t_user_rec, p_maker_id IN smtb_user.maker_id%TYPE,
    p_branches IN t_branch_tab, p_roles IN t_user_role_tab,
    p_ACCLASS_ALLOWED IN VARCHAR2, p_products_allowed IN VARCHAR2
  ) IS
    l_idx PLS_INTEGER; l_prev PLS_INTEGER; l_count PLS_INTEGER;
    l_user_id smtb_user.user_id%TYPE; l_home smtb_user.home_branch%TYPE;
    l_ACCLASS_ALLOWED VARCHAR2(1); l_products_allowed VARCHAR2(1);
  BEGIN
    SAVEPOINT sp_user_create;
    l_user_id := TRIM(p_user.user_id); l_home := TRIM(p_user.home_branch);
    l_ACCLASS_ALLOWED := NVL(p_ACCLASS_ALLOWED, 'Y');
    l_products_allowed := NVL(p_products_allowed, 'Y');

    IF l_user_id IS NULL OR TRIM(p_user.user_name) IS NULL OR l_home IS NULL OR TRIM(p_maker_id) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20001, 'USER_ID, USER_NAME, HOME_BRANCH and MAKER_ID are required');
    END IF;
    IF p_user.max_txn_amt IS NULL OR p_user.max_auth_amt IS NULL THEN
      RAISE_APPLICATION_ERROR(-20002, 'MAX_TXN_AMT and MAX_AUTH_AMT are required');
    END IF;
    IF l_ACCLASS_ALLOWED NOT IN ('Y','N') OR l_products_allowed NOT IN ('Y','N') THEN
      RAISE_APPLICATION_ERROR(-20003, 'ACCLASS_ALLOWED and PRODUCTS_ALLOWED must be Y or N');
    END IF;
    IF p_branches.COUNT = 0 OR p_roles.COUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'At least one branch and one role assignment are required');
    END IF;

    SELECT COUNT(*) INTO l_count FROM smtb_user WHERE user_id = l_user_id;
    IF l_count > 0 THEN RAISE_APPLICATION_ERROR(-20005, 'USER_ID already exists: ' || l_user_id); END IF;
    IF NOT has_branch(p_branches, l_home) THEN
      RAISE_APPLICATION_ERROR(-20006, 'HOME_BRANCH must be assigned to the user');
    END IF;

    l_idx := p_branches.FIRST;
    WHILE l_idx IS NOT NULL LOOP
      IF TRIM(p_branches(l_idx)) IS NULL THEN RAISE_APPLICATION_ERROR(-20007, 'Branch code cannot be empty'); END IF;
      l_prev := p_branches.FIRST;
      WHILE l_prev IS NOT NULL LOOP
        IF l_prev < l_idx AND p_branches(l_prev) = p_branches(l_idx) THEN
          RAISE_APPLICATION_ERROR(-20008, 'Duplicate branch: ' || p_branches(l_idx));
        END IF;
        l_prev := p_branches.NEXT(l_prev);
      END LOOP;
      l_idx := p_branches.NEXT(l_idx);
    END LOOP;

    l_idx := p_roles.FIRST;
    WHILE l_idx IS NOT NULL LOOP
      IF TRIM(p_roles(l_idx).role_id) IS NULL OR TRIM(p_roles(l_idx).branch_code) IS NULL OR TRIM(p_roles(l_idx).module_code) IS NULL THEN
        RAISE_APPLICATION_ERROR(-20009, 'ROLE_ID, BRANCH_CODE and MODULE_CODE are required');
      END IF;
      IF NOT has_branch(p_branches, p_roles(l_idx).branch_code) THEN
        RAISE_APPLICATION_ERROR(-20010, 'Role branch is not assigned to user: ' || p_roles(l_idx).branch_code);
      END IF;
      SELECT COUNT(*) INTO l_count FROM smtb_role_master
       WHERE role_id = p_roles(l_idx).role_id AND auth_stat = 'A' AND record_stat = 'O';
      IF l_count = 0 THEN RAISE_APPLICATION_ERROR(-20011, 'Role is not authorized/open: ' || p_roles(l_idx).role_id); END IF;
      l_prev := p_roles.FIRST;
      WHILE l_prev IS NOT NULL LOOP
        IF l_prev < l_idx AND p_roles(l_prev).role_id = p_roles(l_idx).role_id
          AND p_roles(l_prev).branch_code = p_roles(l_idx).branch_code
          AND p_roles(l_prev).module_code = p_roles(l_idx).module_code THEN
          RAISE_APPLICATION_ERROR(-20012, 'Duplicate role assignment: ' || p_roles(l_idx).role_id);
        END IF;
        l_prev := p_roles.NEXT(l_prev);
      END LOOP;
      l_idx := p_roles.NEXT(l_idx);
    END LOOP;

    INSERT INTO smtb_user (
      user_id, start_date, user_name, user_password, status_changed_on, till_allowed,
      ACCLASS_ALLOWED, products_allowed, branches_allowed, max_override_amt, time_level,
      user_category, user_status, end_date, pwd_changed_on, max_txn_amt, max_auth_amt,
      force_passwd_change, user_language, startup_function, home_branch, fwdrew_count,
      gl_allowed, exit_function, auth_stat, checker_dt_stamp, checker_id, maker_dt_stamp,
      maker_id, mod_no, once_auth, record_stat, user_password_brn, user_id_brn, user_txn_limit
    ) VALUES (
      l_user_id, NVL(p_user.start_date, TRUNC(SYSDATE)), p_user.user_name, NULL, NULL,
      NVL(p_user.till_allowed, 'N'), l_ACCLASS_ALLOWED, l_products_allowed,
      NVL(p_user.branches_allowed, 'Y'), NVL(p_user.max_override_amt, 0), NVL(p_user.time_level, 0),
      NVL(p_user.user_category, 'B'), NVL(p_user.user_status, 'A'), p_user.end_date, NULL,
      p_user.max_txn_amt, p_user.max_auth_amt, NVL(p_user.force_passwd_change, 1),
      NVL(p_user.user_language, 'ENG'), p_user.startup_function, l_home, NVL(p_user.fwdrew_count, 0),
      NVL(p_user.gl_allowed, 'N'), p_user.exit_function, 'U', NULL, NULL, SYSDATE,
      p_maker_id, 1, 'N', 'O', NULL, NULL, p_user.user_txn_limit
    );

    l_idx := p_branches.FIRST;
    WHILE l_idx IS NOT NULL LOOP
      INSERT INTO smtb_user_branches(branch, user_id, auth_stat)
      VALUES (p_branches(l_idx), l_user_id, 'U');
      l_idx := p_branches.NEXT(l_idx);
    END LOOP;

    l_idx := p_roles.FIRST;
    WHILE l_idx IS NOT NULL LOOP
      INSERT INTO smtb_user_role(role_id, user_id, auth_stat, branch_code, module_code)
      VALUES (p_roles(l_idx).role_id, l_user_id, 'U', p_roles(l_idx).branch_code, p_roles(l_idx).module_code);
      l_idx := p_roles.NEXT(l_idx);
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN ROLLBACK TO sp_user_create; RAISE;
  END create_user;
END pkg_user_maintenance;
/
